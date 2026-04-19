# Questa regression driver (batch). Run from repository root:
#   vsim -c -do sim/questa_run.do
#
# Environment:
#   UVM_HOME          (required) path to UVM src, e.g. .../verilog_src/uvm-1.2
#
# Tcl variables (set before `do`, e.g. vsim -c -do "set REGRESSION fast; do sim/questa_run.do"):
#   TESTNAME          Single test when REGRESSION is 0 or unset (default: test_smoke)
#   REGRESSION        0 = single TESTNAME; 1 = full list; "fast" = PR gate subset
#   SKIP_COMPILE      1 = skip vlib/vlog (reuse existing work/)
#   UVM_VERBOSITY     e.g. UVM_LOW (default UVM_LOW)
#   COVERAGE          1 = vsim -coverage + coverage save -onexit per test (sim/ucdb/<test>.ucdb)
#   RANDOM_SEED       if set, passes +ntb_random_seed=<value> to vsim
#
# Outputs:
#   sim/logs/<test>.log     per-test transcript
#   sim/wlf/<test>.wlf      per-test waveform DB (last test also vsim.wlf for single-run compat)
#   sim/regression_summary.txt   appended one line per regression run

transcript on

if {![info exists env(UVM_HOME)]} {
  echo "ERROR: Set UVM_HOME to your UVM src directory (e.g. questa .../verilog_src/uvm-1.2)"
  quit -f
}

set SIMDIR [file dirname [file normalize [info script]]]
set REPOROOT [file normalize [file join $SIMDIR ..]]
cd $REPOROOT

if {![info exists TESTNAME]} {
  set TESTNAME test_smoke
}
if {![info exists REGRESSION]} {
  set REGRESSION 0
}
if {![info exists SKIP_COMPILE]} {
  set SKIP_COMPILE 0
}
if {![info exists UVM_VERBOSITY]} {
  set UVM_VERBOSITY UVM_LOW
}
if {![info exists COVERAGE]} {
  set COVERAGE 0
}

# All runnable tests (must match UVM_TESTNAME / class names in verif/tests/all_tests.sv)
set REGRESSION_TESTS_FULL {
  test_smoke
  test_multi_master
  test_random_stress
  test_in_order_stress
  test_all_regions_deterministic
  test_same_id_multi_txn
  test_long_run
  test_same_addr_race
  test_slow_b_r
  test_slave_backpressure
  test_reset_mid_txn
}

# PR / quick gate (VERIFICATION_PLAN §7)
set REGRESSION_TESTS_FAST {
  test_smoke
  test_multi_master
  test_in_order_stress
}

proc ::get_regression_list {} {
  global REGRESSION REGRESSION_TESTS_FULL REGRESSION_TESTS_FAST
  if {$REGRESSION eq "1" || $REGRESSION eq "true" || $REGRESSION eq "full"} {
    return $REGRESSION_TESTS_FULL
  }
  if {$REGRESSION eq "fast"} {
    return $REGRESSION_TESTS_FAST
  }
  return {}
}

# Return 1 if log indicates failure (UVM report summary or vsim elaboration errors)
proc ::log_failed {logpath} {
  if {![file exists $logpath]} {
    return 1
  }
  set f [open $logpath r]
  set text [read $f]
  close $f
  set uvm_err 0
  set uvm_ftl 0
  foreach line [split $text \n] {
    if {[regexp {^\s*UVM_ERROR\s*:\s*(\d+)\s*$} $line -> n]} {
      set uvm_err $n
    }
    if {[regexp {^\s*UVM_FATAL\s*:\s*(\d+)\s*$} $line -> n]} {
      set uvm_ftl $n
    }
  }
  if {$uvm_err > 0 || $uvm_ftl > 0} {
    return 1
  }
  if {[regexp {\#\s+\*\* Error:} $text]} {
    return 1
  }
  if {[regexp {\#\s+\*\* Fatal:} $text]} {
    return 1
  }
  return 0
}

proc ::run_one_sim {test uvm_verbosity coverage_on seed_arg} {
  global env REPOROOT
  file mkdir [file join $REPOROOT sim logs]
  file mkdir [file join $REPOROOT sim wlf]
  file mkdir [file join $REPOROOT sim ucdb]

  set logf  [file join $REPOROOT sim logs  ${test}.log]
  set wlff  [file join $REPOROOT sim wlf   ${test}.wlf]
  set ucdbf [file join $REPOROOT sim ucdb  ${test}.ucdb]

  transcript file $logf
  echo "\n========================================"
  echo "Running: $test"
  echo "Log:     $logf"
  echo "========================================\n"

  set vsim_cmd [list vsim -c -wlf $wlff -voptargs=+acc]
  if {$coverage_on} {
    lappend vsim_cmd -coverage -onfinish stop
  }
  lappend vsim_cmd work.tb_top +define+UVM_NO_DPI +UVM_TESTNAME=$test +UVM_VERBOSITY=$uvm_verbosity
  if {$seed_arg ne ""} {
    lappend vsim_cmd +ntb_random_seed=$seed_arg
  }
  eval $vsim_cmd

  if {$coverage_on} {
    coverage save -onexit $ucdbf
  }

  run -all
  transcript file transcript
  return [log_failed $logf]
}

# --- Compile ---
if {!$SKIP_COMPILE} {
  vlib work
  vmap work work
  vlog -sv -work work +define+UVM_NO_DPI +incdir+$env(UVM_HOME)/src $env(UVM_HOME)/src/uvm.sv
  vlog -sv -work work +define+UVM_NO_DPI +incdir+$env(UVM_HOME)/src -f sim/compile.f
} else {
  echo "SKIP_COMPILE=1: using existing work library"
}

set seed_opt ""
if {[info exists RANDOM_SEED] && $RANDOM_SEED ne ""} {
  set seed_opt $RANDOM_SEED
}

set cov_on 0
if {$COVERAGE eq "1" || $COVERAGE eq "true"} {
  set cov_on 1
}

set rlist [::get_regression_list]

if {[llength $rlist] > 0} {
  set npass 0
  set nfail 0
  set failed_names {}
  foreach t $rlist {
    if {[run_one_sim $t $UVM_VERBOSITY $cov_on $seed_opt]} {
      incr nfail
      lappend failed_names $t
      echo "\n*** FAIL: $t (see sim/logs/${t}.log)\n"
    } else {
      incr npass
      echo "\n*** PASS: $t\n"
    }
  }
  set sumf [file join $REPOROOT sim regression_summary.txt]
  set ts [clock format [clock seconds] -format {%Y-%m-%d %H:%M:%S}]
  set fh [open $sumf a]
  puts $fh "$ts  REGRESSION  pass=$npass  fail=$nfail  failed: $failed_names"
  close $fh
  echo "\n========== REGRESSION SUMMARY =========="
  echo "Passed: $npass / [llength $rlist]"
  echo "Failed: $nfail / [llength $rlist]"
  if {$nfail > 0} {
    echo "Failed tests: $failed_names"
  }
  echo "Summary line appended to: $sumf"
  echo "========================================\n"
  if {$nfail > 0} {
    quit -code 2
  }
} else {
  if {[run_one_sim $TESTNAME $UVM_VERBOSITY $cov_on $seed_opt]} {
    quit -code 2
  }
}

quit -f

// TB-controlled reset for DUT ARESETn (runtime pulse for test_reset_mid_txn).
interface axi_tb_rst_if (input logic aclk);
  logic rst_n;
endinterface

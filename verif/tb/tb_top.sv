`timescale 1ns/1ps
module tb_top;
  import uvm_pkg::*;
  import axi_pkg::*;
  import tb_tests_pkg::*;

  logic ACLK;
  logic ARESETn;

  axi_tb_rst_if rst_if (.aclk(ACLK));
  assign ARESETn = rst_if.rst_n;

  initial begin
    ACLK = 1'b0;
    forever #5 ACLK = ~ACLK;
  end

  initial begin
    rst_if.rst_n = 1'b0;
    repeat (8) @(posedge ACLK);
    rst_if.rst_n = 1'b1;
  end

  initial begin
    uvm_config_db#(virtual axi_tb_rst_if)::set(null, "*", "rst_vif", rst_if);
  end

  axi_if mst_if[4] (.aclk(ACLK), .aresetn(ARESETn));
  axi_if slv_if[4] (.aclk(ACLK), .aresetn(ARESETn));

  initial begin
    axi_tb_vif_holder::mst[0] = mst_if[0];
    axi_tb_vif_holder::mst[1] = mst_if[1];
    axi_tb_vif_holder::mst[2] = mst_if[2];
    axi_tb_vif_holder::mst[3] = mst_if[3];
    axi_tb_vif_holder::slv[0] = slv_if[0];
    axi_tb_vif_holder::slv[1] = slv_if[1];
    axi_tb_vif_holder::slv[2] = slv_if[2];
    axi_tb_vif_holder::slv[3] = slv_if[3];
  end

  initial begin
    mst_if[0].awvalid = 1'b0; mst_if[0].wvalid = 1'b0; mst_if[0].arvalid = 1'b0; mst_if[0].bready = 1'b0; mst_if[0].rready = 1'b0;
    mst_if[1].awvalid = 1'b0; mst_if[1].wvalid = 1'b0; mst_if[1].arvalid = 1'b0; mst_if[1].bready = 1'b0; mst_if[1].rready = 1'b0;
    mst_if[2].awvalid = 1'b0; mst_if[2].wvalid = 1'b0; mst_if[2].arvalid = 1'b0; mst_if[2].bready = 1'b0; mst_if[2].rready = 1'b0;
    mst_if[3].awvalid = 1'b0; mst_if[3].wvalid = 1'b0; mst_if[3].arvalid = 1'b0; mst_if[3].bready = 1'b0; mst_if[3].rready = 1'b0;
    slv_if[0].awready = 1'b1; slv_if[0].wready = 1'b1; slv_if[0].arready = 1'b1;
    slv_if[0].bvalid = 1'b0; slv_if[0].rvalid = 1'b0;
    slv_if[1].awready = 1'b1; slv_if[1].wready = 1'b1; slv_if[1].arready = 1'b1;
    slv_if[1].bvalid = 1'b0; slv_if[1].rvalid = 1'b0;
    slv_if[2].awready = 1'b1; slv_if[2].wready = 1'b1; slv_if[2].arready = 1'b1;
    slv_if[2].bvalid = 1'b0; slv_if[2].rvalid = 1'b0;
    slv_if[3].awready = 1'b1; slv_if[3].wready = 1'b1; slv_if[3].arready = 1'b1;
    slv_if[3].bvalid = 1'b0; slv_if[3].rvalid = 1'b0;
  end

  axi_interconnect dut (
      .ACLK(ACLK),
      .ARESETn(ARESETn),
      .PROC0_AWREADY(mst_if[0].awready),
      .PROC0_AWID(mst_if[0].awid),
      .PROC0_AWADDR(mst_if[0].awaddr),
      .PROC0_AWVALID(mst_if[0].awvalid),
      .PROC0_WREADY(mst_if[0].wready),
      .PROC0_WID(mst_if[0].wid),
      .PROC0_WDATA(mst_if[0].wdata),
      .PROC0_WVALID(mst_if[0].wvalid),
      .PROC0_BID(mst_if[0].bid),
      .PROC0_BRESP(mst_if[0].bresp),
      .PROC0_BVALID(mst_if[0].bvalid),
      .PROC0_BREADY(mst_if[0].bready),
      .PROC0_ARREADY(mst_if[0].arready),
      .PROC0_ARID(mst_if[0].arid),
      .PROC0_ARADDR(mst_if[0].araddr),
      .PROC0_ARVALID(mst_if[0].arvalid),
      .PROC0_RID(mst_if[0].rid),
      .PROC0_RDATA(mst_if[0].rdata),
      .PROC0_RVALID(mst_if[0].rvalid),
      .PROC0_RREADY(mst_if[0].rready),
      .PROC1_AWREADY(mst_if[1].awready),
      .PROC1_AWID(mst_if[1].awid),
      .PROC1_AWADDR(mst_if[1].awaddr),
      .PROC1_AWVALID(mst_if[1].awvalid),
      .PROC1_WREADY(mst_if[1].wready),
      .PROC1_WID(mst_if[1].wid),
      .PROC1_WDATA(mst_if[1].wdata),
      .PROC1_WVALID(mst_if[1].wvalid),
      .PROC1_BID(mst_if[1].bid),
      .PROC1_BRESP(mst_if[1].bresp),
      .PROC1_BVALID(mst_if[1].bvalid),
      .PROC1_BREADY(mst_if[1].bready),
      .PROC1_ARREADY(mst_if[1].arready),
      .PROC1_ARID(mst_if[1].arid),
      .PROC1_ARADDR(mst_if[1].araddr),
      .PROC1_ARVALID(mst_if[1].arvalid),
      .PROC1_RID(mst_if[1].rid),
      .PROC1_RDATA(mst_if[1].rdata),
      .PROC1_RVALID(mst_if[1].rvalid),
      .PROC1_RREADY(mst_if[1].rready),
      .PROC2_AWREADY(mst_if[2].awready),
      .PROC2_AWID(mst_if[2].awid),
      .PROC2_AWADDR(mst_if[2].awaddr),
      .PROC2_AWVALID(mst_if[2].awvalid),
      .PROC2_WREADY(mst_if[2].wready),
      .PROC2_WID(mst_if[2].wid),
      .PROC2_WDATA(mst_if[2].wdata),
      .PROC2_WVALID(mst_if[2].wvalid),
      .PROC2_BID(mst_if[2].bid),
      .PROC2_BRESP(mst_if[2].bresp),
      .PROC2_BVALID(mst_if[2].bvalid),
      .PROC2_BREADY(mst_if[2].bready),
      .PROC2_ARREADY(mst_if[2].arready),
      .PROC2_ARID(mst_if[2].arid),
      .PROC2_ARADDR(mst_if[2].araddr),
      .PROC2_ARVALID(mst_if[2].arvalid),
      .PROC2_RID(mst_if[2].rid),
      .PROC2_RDATA(mst_if[2].rdata),
      .PROC2_RVALID(mst_if[2].rvalid),
      .PROC2_RREADY(mst_if[2].rready),
      .PROC3_AWREADY(mst_if[3].awready),
      .PROC3_AWID(mst_if[3].awid),
      .PROC3_AWADDR(mst_if[3].awaddr),
      .PROC3_AWVALID(mst_if[3].awvalid),
      .PROC3_WREADY(mst_if[3].wready),
      .PROC3_WID(mst_if[3].wid),
      .PROC3_WDATA(mst_if[3].wdata),
      .PROC3_WVALID(mst_if[3].wvalid),
      .PROC3_BID(mst_if[3].bid),
      .PROC3_BRESP(mst_if[3].bresp),
      .PROC3_BVALID(mst_if[3].bvalid),
      .PROC3_BREADY(mst_if[3].bready),
      .PROC3_ARREADY(mst_if[3].arready),
      .PROC3_ARID(mst_if[3].arid),
      .PROC3_ARADDR(mst_if[3].araddr),
      .PROC3_ARVALID(mst_if[3].arvalid),
      .PROC3_RID(mst_if[3].rid),
      .PROC3_RDATA(mst_if[3].rdata),
      .PROC3_RVALID(mst_if[3].rvalid),
      .PROC3_RREADY(mst_if[3].rready),
      .SLAVE4_AWREADY(slv_if[0].awready),
      .SLAVE4_AWID(slv_if[0].awid),
      .SLAVE4_AWADDR(slv_if[0].awaddr),
      .SLAVE4_AWVALID(slv_if[0].awvalid),
      .SLAVE4_WREADY(slv_if[0].wready),
      .SLAVE4_WID(slv_if[0].wid),
      .SLAVE4_WDATA(slv_if[0].wdata),
      .SLAVE4_WVALID(slv_if[0].wvalid),
      .SLAVE4_BID(slv_if[0].bid),
      .SLAVE4_BRESP(slv_if[0].bresp),
      .SLAVE4_BVALID(slv_if[0].bvalid),
      .SLAVE4_BREADY(slv_if[0].bready),
      .SLAVE4_ARREADY(slv_if[0].arready),
      .SLAVE4_ARID(slv_if[0].arid),
      .SLAVE4_ARADDR(slv_if[0].araddr),
      .SLAVE4_ARVALID(slv_if[0].arvalid),
      .SLAVE4_RID(slv_if[0].rid),
      .SLAVE4_RDATA(slv_if[0].rdata),
      .SLAVE4_RVALID(slv_if[0].rvalid),
      .SLAVE4_RREADY(slv_if[0].rready),
      .SLAVE5_AWREADY(slv_if[1].awready),
      .SLAVE5_AWID(slv_if[1].awid),
      .SLAVE5_AWADDR(slv_if[1].awaddr),
      .SLAVE5_AWVALID(slv_if[1].awvalid),
      .SLAVE5_WREADY(slv_if[1].wready),
      .SLAVE5_WID(slv_if[1].wid),
      .SLAVE5_WDATA(slv_if[1].wdata),
      .SLAVE5_WVALID(slv_if[1].wvalid),
      .SLAVE5_BID(slv_if[1].bid),
      .SLAVE5_BRESP(slv_if[1].bresp),
      .SLAVE5_BVALID(slv_if[1].bvalid),
      .SLAVE5_BREADY(slv_if[1].bready),
      .SLAVE5_ARREADY(slv_if[1].arready),
      .SLAVE5_ARID(slv_if[1].arid),
      .SLAVE5_ARADDR(slv_if[1].araddr),
      .SLAVE5_ARVALID(slv_if[1].arvalid),
      .SLAVE5_RID(slv_if[1].rid),
      .SLAVE5_RDATA(slv_if[1].rdata),
      .SLAVE5_RVALID(slv_if[1].rvalid),
      .SLAVE5_RREADY(slv_if[1].rready),
      .SLAVE6_AWREADY(slv_if[2].awready),
      .SLAVE6_AWID(slv_if[2].awid),
      .SLAVE6_AWADDR(slv_if[2].awaddr),
      .SLAVE6_AWVALID(slv_if[2].awvalid),
      .SLAVE6_WREADY(slv_if[2].wready),
      .SLAVE6_WID(slv_if[2].wid),
      .SLAVE6_WDATA(slv_if[2].wdata),
      .SLAVE6_WVALID(slv_if[2].wvalid),
      .SLAVE6_BID(slv_if[2].bid),
      .SLAVE6_BRESP(slv_if[2].bresp),
      .SLAVE6_BVALID(slv_if[2].bvalid),
      .SLAVE6_BREADY(slv_if[2].bready),
      .SLAVE6_ARREADY(slv_if[2].arready),
      .SLAVE6_ARID(slv_if[2].arid),
      .SLAVE6_ARADDR(slv_if[2].araddr),
      .SLAVE6_ARVALID(slv_if[2].arvalid),
      .SLAVE6_RID(slv_if[2].rid),
      .SLAVE6_RDATA(slv_if[2].rdata),
      .SLAVE6_RVALID(slv_if[2].rvalid),
      .SLAVE6_RREADY(slv_if[2].rready),
      .SLAVE7_AWREADY(slv_if[3].awready),
      .SLAVE7_AWID(slv_if[3].awid),
      .SLAVE7_AWADDR(slv_if[3].awaddr),
      .SLAVE7_AWVALID(slv_if[3].awvalid),
      .SLAVE7_WREADY(slv_if[3].wready),
      .SLAVE7_WID(slv_if[3].wid),
      .SLAVE7_WDATA(slv_if[3].wdata),
      .SLAVE7_WVALID(slv_if[3].wvalid),
      .SLAVE7_BID(slv_if[3].bid),
      .SLAVE7_BRESP(slv_if[3].bresp),
      .SLAVE7_BVALID(slv_if[3].bvalid),
      .SLAVE7_BREADY(slv_if[3].bready),
      .SLAVE7_ARREADY(slv_if[3].arready),
      .SLAVE7_ARID(slv_if[3].arid),
      .SLAVE7_ARADDR(slv_if[3].araddr),
      .SLAVE7_ARVALID(slv_if[3].arvalid),
      .SLAVE7_RID(slv_if[3].rid),
      .SLAVE7_RDATA(slv_if[3].rdata),
      .SLAVE7_RVALID(slv_if[3].rvalid),
      .SLAVE7_RREADY(slv_if[3].rready)
  );

  initial begin
    run_test();
  end
endmodule

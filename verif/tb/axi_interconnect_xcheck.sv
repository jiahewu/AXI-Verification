// DESIGN_SPEC §10.4 / §15: routing_logic grant4_3 was historically reviewed; undriven grants
// can manifest as X on datapath. These checks flag unknowns on visible slave AXI channels.
module axi_slave_port_xcheck (
    input logic clk,
    input logic rst_n,
    input logic awvalid,
    input logic awready,
    input logic [31:0] awaddr,
    input logic wvalid,
    input logic wready,
    input logic [127:0] wdata,
    input logic arvalid,
    input logic arready,
    input logic [31:0] araddr
);
  property p_known_aw;
    @(posedge clk) disable iff (!rst_n)
      awvalid |-> !$isunknown({awaddr, awvalid});
  endproperty
  property p_known_w;
    @(posedge clk) disable iff (!rst_n)
      wvalid |-> !$isunknown({wdata, wvalid});
  endproperty
  property p_known_ar;
    @(posedge clk) disable iff (!rst_n)
      arvalid |-> !$isunknown({araddr, arvalid});
  endproperty
  as_aw : assert property (p_known_aw);
  as_w  : assert property (p_known_w);
  as_ar : assert property (p_known_ar);

  // Lightweight handshake coverage (VERIFICATION_PLAN §4.2 / §6.2)
  c_aw_hs : cover property (@(posedge clk) disable iff (!rst_n) awvalid && awready);
  c_w_hs  : cover property (@(posedge clk) disable iff (!rst_n) wvalid && wready);
  c_ar_hs : cover property (@(posedge clk) disable iff (!rst_n) arvalid && arready);
endmodule

bind axi_interconnect axi_slave_port_xcheck u_x_s4 (
    .clk(ACLK),
    .rst_n(ARESETn),
    .awvalid(SLAVE4_AWVALID),
    .awready(SLAVE4_AWREADY),
    .awaddr(SLAVE4_AWADDR),
    .wvalid(SLAVE4_WVALID),
    .wready(SLAVE4_WREADY),
    .wdata(SLAVE4_WDATA),
    .arvalid(SLAVE4_ARVALID),
    .arready(SLAVE4_ARREADY),
    .araddr(SLAVE4_ARADDR)
);
bind axi_interconnect axi_slave_port_xcheck u_x_s5 (
    .clk(ACLK),
    .rst_n(ARESETn),
    .awvalid(SLAVE5_AWVALID),
    .awready(SLAVE5_AWREADY),
    .awaddr(SLAVE5_AWADDR),
    .wvalid(SLAVE5_WVALID),
    .wready(SLAVE5_WREADY),
    .wdata(SLAVE5_WDATA),
    .arvalid(SLAVE5_ARVALID),
    .arready(SLAVE5_ARREADY),
    .araddr(SLAVE5_ARADDR)
);
bind axi_interconnect axi_slave_port_xcheck u_x_s6 (
    .clk(ACLK),
    .rst_n(ARESETn),
    .awvalid(SLAVE6_AWVALID),
    .awready(SLAVE6_AWREADY),
    .awaddr(SLAVE6_AWADDR),
    .wvalid(SLAVE6_WVALID),
    .wready(SLAVE6_WREADY),
    .wdata(SLAVE6_WDATA),
    .arvalid(SLAVE6_ARVALID),
    .arready(SLAVE6_ARREADY),
    .araddr(SLAVE6_ARADDR)
);
bind axi_interconnect axi_slave_port_xcheck u_x_s7 (
    .clk(ACLK),
    .rst_n(ARESETn),
    .awvalid(SLAVE7_AWVALID),
    .awready(SLAVE7_AWREADY),
    .awaddr(SLAVE7_AWADDR),
    .wvalid(SLAVE7_WVALID),
    .wready(SLAVE7_WREADY),
    .wdata(SLAVE7_WDATA),
    .arvalid(SLAVE7_ARVALID),
    .arready(SLAVE7_ARREADY),
    .araddr(SLAVE7_ARADDR)
);

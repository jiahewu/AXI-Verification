// Minimal AXI3-style interface (128-bit data, separate WID) for axi_interconnect TB.
`ifndef AXI_IF_SV
`define AXI_IF_SV

interface axi_if (
    input logic aclk,
    input logic aresetn
);
  logic [2:0] awid, wid, arid, rid, bid;
  logic [31:0] awaddr, araddr;
  logic [127:0] wdata, rdata;
  logic awvalid, awready;
  logic wvalid, wready;
  logic [1:0] bresp;
  logic bvalid, bready;
  logic arvalid, arready;
  logic rvalid, rready;

  modport MST (
      output awid, awaddr, awvalid, wid, wdata, wvalid,
      output arid, araddr, arvalid, bready, rready,
      input awready, wready, bid, bresp, bvalid,
      input arready, rid, rdata, rvalid
  );

  modport MST_MON (
      input awid, awaddr, awvalid, awready, wid, wdata, wvalid, wready,
      input arid, araddr, arvalid, arready,
      input bid, bresp, bvalid, bready,
      input rid, rdata, rvalid, rready
  );

  modport SLV (
      input awid, awaddr, awvalid, wid, wdata, wvalid,
      input arid, araddr, arvalid,
      output awready, wready, arready, bready, rready,
      output bid, bresp, bvalid, rid, rdata, rvalid
  );

  modport SLV_MON (
      input awid, awaddr, awvalid, awready, wid, wdata, wvalid, wready,
      input arid, araddr, arvalid, arready,
      input bid, bresp, bvalid, bready,
      input rid, rdata, rvalid, rready
  );
endinterface

`endif

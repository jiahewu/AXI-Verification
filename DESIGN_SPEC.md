# AXI Interconnect — Detailed Design Specification

This document is derived from the RTL in `des/`. It describes architecture, interfaces, packet format, and module behavior.

## 1. Document control

| Item | Value |
|------|--------|
| **Top module** | `axi_interconnect` (`des/axi_interconnect.v`) |
| **Purpose** | Connect **4 AXI masters** (PROC0–PROC3) to **4 AXI slaves** (SLAVE4–SLAVE7) via an **8-node 2×4 mesh NoC** with packetized flits. |
| **Style** | AXI3-oriented (separate **WID**; 128-bit **WDATA/RDATA**). |

### 1.1 Verification-oriented ordering contract

For **functional verification** of this interconnect (see `VERIFICATION_PLAN.md`), the following **port-level** rules are assumed unless stated otherwise:

- **Per master, no AXI-style out-of-order completion** at PROC0–PROC3: **read** responses (**R**) are expected in the same order as **issued read addresses (AR)**. **Write** responses (**B**) are expected in the same order as completed **AW+W** pairs.
- **Per master, write visibility order**: the sequence of write transactions reaching a slave (AW+W accepted at the slave) preserves the **issue order** of those transactions from that master (the RTL uses per-MID staging and arbitration; see §7–§8).
- Internal **CTR** / **reorder buffers** in `SI` and `master_interface` exist to **tag and match** flits through the NoC; they do **not** change the verification contract above for supported testbench stimulus.

---

## 2. External interface summary

### 2.1 Global

- **ACLK**: Single clock domain for interconnect and NoC.
- **ARESETn**: Active-low reset (used by AXI-side FIFOs and interfaces; `network` port `reset` is tied to **ARESETn**).

### 2.2 Per-master ports (PROC0 … PROC3)

Each master presents a full AXI read/write port:

| Channel | Width / notes |
|---------|----------------|
| Write address | AWID[2:0], AWADDR[31:0], AWVALID/AWREADY |
| Write data | WID[2:0], WDATA[127:0], WVALID/WREADY |
| Write response | BID, BRESP[1:0], BVALID/BREADY |
| Read address | ARID, ARADDR, ARVALID/ARREADY |
| Read data | RID, RDATA[127:0], RVALID/RREADY |

### 2.3 Per-slave ports (SLAVE4 … SLAVE7)

Same signal set, **directions reversed** (interconnect drives AW/W/AR/BREADY/RREADY toward the slave).

### 2.4 Configured identifiers

| Instance | Role | Parameter |
|----------|------|-----------|
| `SI0` … `SI3` | Master-side NI | `MASTERID` = `3'b000` … `3'b011` |
| `MI4` … `MI7` | Slave-side NI | `SLAVEID` = `3'b100` … `3'b111` |

Slave **physical** selection on the packet path uses **address bits [5:4]** as a 2-bit region index; SID is encoded as `{1'b1, AWADDR[5:4]}` / `{1'b1, ARADDR[5:4]}` (i.e. **3-bit IDs 4–7** for slaves 0–3 of the four memories).

---

## 3. High-level architecture

```mermaid
flowchart TB
  subgraph masters [Masters PROC0-3]
    M0[PROC0]
    M1[PROC1]
    M2[PROC2]
    M3[PROC3]
  end
  subgraph ni_m [Master-side NI SI]
    SI0[SI MASTERID=0]
    SI1[SI MASTERID=1]
    SI2[SI MASTERID=2]
    SI3[SI MASTERID=3]
  end
  subgraph noc [network 8 routers 2x4 mesh]
    R0[R0] --- R1[R1] --- R2[R2] --- R3[R3]
    R0 --- R4[R4]
    R1 --- R5[R5]
    R2 --- R6[R6]
    R3 --- R7[R7]
    R4 --- R5 --- R6 --- R7
  end
  subgraph ni_s [Slave-side NI master_interface]
    MI4[MI SLAVEID=4]
    MI5[MI SLAVEID=5]
    MI6[MI SLAVEID=6]
    MI7[MI SLAVEID=7]
  end
  subgraph slaves [Slaves SLAVE4-7]
    S4[SLAVE4]
    S5[SLAVE5]
    S6[SLAVE6]
    S7[SLAVE7]
  end
  M0 --> SI0 --> R0
  M1 --> SI1 --> R1
  M2 --> SI2 --> R2
  M3 --> SI3 --> R3
  R4 --> MI4 --> S4
  R5 --> MI5 --> S5
  R6 --> MI6 --> S6
  R7 --> MI7 --> S7
```

- **Master path**: AXI → **`SI`** (packetize, FIFO, reorder responses) → **router PE port** → mesh → destination slave router PE.
- **Slave path**: **`master_interface`** depacketizes from NoC → AXI toward memory → repacketizes **B** / **R** back into the NoC.

---

## 4. NoC topology and router port mapping

### 4.1 Physical layout (from `network.v`)

Routers form a **2×4 grid**:

- **Top row**: R0, R1, R2, R3 — each attached to one **`SI`** (master NI).
- **Bottom row**: R4, R5, R6, R7 — each attached to one **`master_interface`** (slave NI).

**Links** (direction naming from `router.v` comments):

| Direction | Meaning |
|-----------|---------|
| **1 (xp)** | +X toward R(i+1) |
| **2 (xn)** | −X toward R(i−1) |
| **3 (yp)** | +Y “down” toward Ri+4 |
| **4 (yn)** | −Y “up” toward Ri−4 |
| **5 (PE)** | Processing element (AXI NI) |

Boundary routers tie off unused **in_valid** / **out_ready** to `0` so packets do not leave the mesh.

### 4.2 Handshake at NI ↔ router

For each router **PE**:

- **Into NoC**: `rN_writevalid` + `rN_in_din5[159:0]` when the NI has a packet; `rN_in_ready5` backpressures the NI.
- **From NoC**: `rN_out_write` = `out_valid5 & rN_readvalid`; `rN_out_dout5` is the 160-bit packet when valid.

---

## 5. Packet and flit format

### 5.1 Physical unit

- **One packet** = **5 × 32-bit phits** = **160 bits**.
- **PE_FIFO1** (ingress to router): stores **2 × 160-bit** packets; read side exposes **32-bit** phits to the mesh FIFOs.
- **PE_FIFO2** (egress from router): accepts **32-bit** phits and assembles **160-bit** packets for the NI.

### 5.2 Header phit (first 32 bits) — logical fields

Fields used across `SI`, `master_interface`, and `router` (bit ranges as in RTL):

| Bits | Field | Role |
|------|--------|------|
| [31:29] | Trans_ID / ID | AXI ID (AWID/WID/ARID/BID/RID context) |
| [28:26] | CTR | Transaction counter / tag for reorder |
| [25:23] | MID | Master ID (0–3) |
| [22:20] | SID | Slave ID (4–7 in this design) |
| [19:17] | Type_ID | Transaction type (see §6.1) |
| [16] | Valid | Qualifies header for routing (`routing_logic`) |
| [15:10] | Hop / route | Filled at PE ingress from **LUT**; decremented per hop in dimension order |
| [15:0] lower | Misc | Lower bits may be zeroed in some paths; BRESP packed in specific response packets |

**Payload phits**: bits **[159:32]** of the 160-bit word carry **128-bit** AXI payload (e.g. **WDATA**, **RDATA**) in the upper 128 bits of the packed word, consistent with `master_interface` / `SI` assignments.

### 5.3 Routing subfield in header [15:10] (6 bits)

From `router.v` comments and LUT usage:

- **x_direction** [15], **x_hct** [14:13] (remaining hops in X)
- **y_direction** [12], **y_hct** [11:10] (remaining hops in Y)

**PE ingress**: `hop_info = lut[{MID,SID}]` or swapped `{SID,MID}` depending on **Type_ID** (master→slave vs slave→master). Written into **new_in_dout5[15:10]** when `header_5` is true.

**Mesh ingress (ports 1–4)**: On header phit, decrement **x_hct** first if non-zero, else **y_hct** (dimension-order / XY-style).

### 5.4 Header hold time

RTL comment: routing info must remain valid for **5 clocks** (one header + four data phits). `headerdata_*` is updated when `header_*` is true; `routing_logic` uses these registered headers with `in_dout*` for data muxing.

---

## 6. Transaction types and direction

### 6.1 Type_ID (`slave_interface_task.v` / `master_interface_task.v`)

| Encoding | Name | Typical direction |
|----------|------|-------------------|
| `3'b000` | WRITEADDRESS | Master → slave |
| `3'b001` | WRITEDATA | Master → slave |
| `3'b010` | READADDRESS | Master → slave |
| `3'b011` | WRITERESPONSE | Slave → master |
| `3'b100` | READDATA | Slave → master |

**LUT selection** (`router.v`): For Type_ID in `{000,001,010}` use **sd1 = {MID,SID}**; else use **sd2 = {SID,MID}** for return traffic.

---

## 7. Master-side network interface (`SI`)

**Module**: `SI` (`des/slave_interface_task.v`) — naming is historical (“slave interface” on the **master** side).

### 7.1 Functions

1. **Packetize** AW, W, AR into **160-bit** `w_packet` when channels handshake.
2. **M2R FIFO** (depth 8, width 160): decouples master from NoC; **`IF_valid`** = not empty; read when **`router_ready`**.
3. **R2M FIFO**: absorbs **`router_valid`** from NoC; **`IF_ready`** = not full.
4. **Reorder**:
   - **Read data**: 8-entry `Rdbuff`; match on **CTR** from packet `[28:26]`; commit in FIFO order at read pointer.
   - **Write response**: 8-entry `WRbuff`; tag with **{CTR,SID}**; match **{resp_packet[28:26], resp_packet[22:20]}** on return.

### 7.2 READY generation / backpressure

- **AWREADY / WREADY / ARREADY** depend on:
  - Reorder buffer not full (pointer delta ≠ 8),
  - M2R FIFO space; if **`packet_valid`**, require **≥2** free slots (`!M2R_fifo_one && !M2R_fifo_full`) so the assembled packet can be written next cycle.

### 7.3 Address decode for slave and CTR

- **Slave index**: **AWADDR[5:4]** / **ARADDR[5:4]** selects one of four per-master **CTR*** counters (CTR0–CTR3) for write tagging; **RdCTR** for reads.
- **SID** = `{1'b1, addr[5:4]}`.

### 7.4 AXI assumptions (documented in RTL)

Comments state the implementation assumes the **master does not drive all channels in a fully concurrent AXI-compliant way**; strict AXI would require arbitration among simultaneous channel winners before a single packet stream.

---

## 8. Slave-side network interface (`master_interface`)

**Module**: `master_interface` (`des/master_interface_task.v`).

### 8.1 Ingress from NoC (R2S_FIFO)

- **Depth 8**, width **160**.
- **S_put** = `router_valid && !RTS_full`.
- **S_get** pulls one beat when:
  - **WRITEADDRESS / WRITEDATA**: target **write reorder table** row for **MID** has space (per **CTR**),
  - **READADDRESS**: **Read_Addr_FIFO** not full.

### 8.2 Write path — four reorder tables

- **table0…table3**: one per **master** (MID 0–3).
- Each has **8 entries** × **165 bits**: address valid bit, data valid bit, AWADDR, WDATA, Trans_ID, etc. (as in RTL).
- **Complete write**: entry valid when **address and data** bits are both set.

### 8.3 Arbitration to slave

- **Round-robin** rotating **`write_priority`** among four masters when **`resev==0`** and at least one table has a complete entry.
- When granted: **`AWVALID` and `WVALID`** asserted together (**`resev`** set) presenting **AW*** / **W*** from the granted table entry.
- On **WREADY && WVALID**: clear entry, bump **rd_ptr**, rotate priority, clear **`resev`**, latch **temp_CTR**, **temp_MID**, **temp_addr** for **B** packetization.

### 8.4 Read address path

- **Read_Addr_FIFO**: depth **64**, width **41** — holds **Trans_ID, CTR, MID, ARADDR** for ordering read responses.
- **ARVALID** = `!read_addr_empty`; pops on **ARREADY && ARVALID**, latching **temp_CTR/temp_MID** for **R** response packing.

### 8.5 Egress to NoC (S2R_FIFO)

- **BREADY / RREADY** = `!STRfull` (backpressure).
- On **BVALID && BREADY** or **RVALID && RREADY**: build **STRdata_in** with IDs, CTR, MID, **SLAVEID** parameter, Type **WRITERESPONSE** or **READDATA**, and payload.

### 8.6 AXI assumptions (documented in RTL)

Comments note **ordered single-channel slave** behavior; not a full AXI4 **interconnect + slave** independence model.

---

## 9. Router (`router.v`)

### 9.1 Structure

- **4 × `fifo`** (depth 10, width 32): mesh **input** and **output** buffers.
- **PE_FIFO1** / **PE_FIFO2**: 160-bit ↔ 32-bit conversion at port 5.
- **`routing_logic`**: computes **in_get** / **out_put** and **out_din*** mux from headers and FIFO full/empty.

### 9.2 Input handshake

- **in_putN** = **in_validN && in_fullbarN** (ready = **full_bar** semantics from `fifo`).
- **in_getN** from **`routing_logic`** when a grant wins and path is ready.

### 9.3 Output handshake

- **out_validN** = **out_emptybarN**; **out_getN** = **out_readyN && out_emptybarN**.

### 9.4 Header counters

- **hcnt_1…5**: count phits (0–4) to mark **header_*** when first phit of a packet is at buffer head (combined with **empty_bar**).

### 9.5 LUT

- **64×6** entries, indexed by **{source_id[2:0], dest_id[2:0]}**; loaded on **reset==0** (same polarity as rest of block — active-low reset for this always block). Provides first-hop **hop_info** for packets entering from **PE**.

---

## 10. Routing logic (`routing_logic.v`)

### 10.1 Decision inputs

From **header_*** (registered header):

- **valid_*** = **[16]**
- **xhop** = **[14:13]**, **yhop** = **[11:10]**
- **xdir** = **[15]**, **ydir** = **[12]**

### 10.2 Request rules (conceptual)

- **xp output (1)**: inputs 2 or 5 need **xhop≠0**, **xdir==0** (negative X toward port 1 per code — interpret consistently with mesh tie-offs).
- **xn output (2)**: inputs 1 or 5 with **xdir==1**.
- **yp output (3)**: inputs 1, 2, or 5 with **yhop≠0**, **ydir==0**, **xhop==0**.
- **yn output (4)**: inputs 1, 2, or 5 with **ydir==1**, **xhop==0**.
- **PE output (5)**: inputs 3 or 4 with **xhop==0 && yhop==0** (arrived at destination row/column for vertical injection/ejection topology).

### 10.3 Arbitration

- Five **`Arbiter`** instances: **xp**, **xn**, **yp**, **yn**, **pe**; 2–3 requesters per output depending on port.

### 10.4 Datapath mux

- **out_dinK** selects **in_dout*** according to **grant***.

**Implementation note**: The **yp** mux for **out_din3** references **`grant4_3`** in one branch while only **`grant1_3`, `grant2_3`, `grant5_3`** are declared — this is inconsistent in RTL and should be tracked as a **bug/verification** item if sim/synth fails.

---

## 11. Arbiter (`Arbitration_Logic.v` — module `Arbiter`)

- **LRU-ordered** priority among up to **4** **`Req*`** lines.
- When a grant is active, **counter** runs **0→4**; **`gnt`** held for the packet duration (5 cycles intent).
- **`reset==0`**: initialize LRU order and clear grants (matches active-low reset).

---

## 12. Generic FIFO (`gen_fifo.v` — module `fifo`)

- Parameterized **DEPTH** and **DATA_WIDTH**.
- **Pointer** MSB extension supports **DEPTH not power of 2** (e.g. depth 10).
- **full_bar** / **empty_bar** naming: **empty** = `~empty_bar`, **full** = `~full_bar`.
- **one_location**: asserted when exactly one free slot remains (used by **SI** for packet spacing).

---

## 13. Reset and clocking

- **Single clock** (**ACLK** / `clk`).
- **ARESETn** low: resets AXI-side logic and FIFOs using **`resetn`**.
- **`network` / `router` / `PE_FIFO*`** use **`reset`** wired to **ARESETn**; **`reset==0`** in `router` LUT block is the **asserted reset** condition for that always block (active low).

---

## 14. Source file index

| File | Role |
|------|------|
| `axi_interconnect.v` | Top-level instantiation |
| `network.v` | Eight-router mesh wiring |
| `router.v` | Per-node router, LUT, header update |
| `routing_logic.v` | Crossbar request/grant and mux |
| `Arbitration_Logic.v` | `Arbiter` |
| `slave_interface_task.v` | `SI` master-side NI |
| `master_interface_task.v` | `master_interface` slave-side NI |
| `gen_fifo.v` | `fifo` |
| `PE_FIFO1.v` / `PE_FIFO2.v` | PE 160↔32 conversion |

---

## 15. Verification and integration notes

1. **Address map**: Only **bits [5:4]** select among four slaves; full memory map is **system-defined** outside this RTL.
2. **AXI compliance**: Master and slave behaviors are **restricted** as noted in comments; formal AXI conformance would need independent channel progress, **ID** handling, and slave reorder assumptions revisited.
3. **RTL consistency**: **`routing_logic`** `grant4_3` vs declared grants should be checked in simulation.
4. **Debug**: **SI** can open **`./results/BRESP_addr*.dump`** per **MASTERID** for write-response address tracing.

import uvm_pkg::*;
`include "uvm_macros.svh"

// ============================================================
// bus_monitor — PHANTOM Coherence Testbench
//
// KEY FIXES:
//  1. Trigger on grant (not busRd) so core_id is unambiguous.
//  2. Snapshot snoop signals at the grant edge — shared_bus.v
//     asserts snoop on the same cycle as grant; by the next
//     posedge they are already deasserted.
//  3. Watch for supply_valid across all subsequent cycles —
//     peer cache takes 1 cycle after snoop to look up & respond.
//  4. grant=1 stamped on every req_tx (we only enter here when grant fires).
//  5. bus_busy forwarded on both req and cmp transactions.
// ============================================================

class bus_monitor extends uvm_monitor;
    `uvm_component_utils(bus_monitor)

    virtual bus_if vif;
    uvm_analysis_port #(bus_transaction) ap;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        if (!uvm_config_db#(virtual bus_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "Missing Virtual Interface")
    endfunction

    virtual task run_phase(uvm_phase phase);
        forever begin
            @(posedge vif.clk);

            // Trigger on grant — grant and busRd/RdX/Upgr are co-asserted
            // by shared_bus.v in the same always block, so reading them
            // here at the trigger posedge gives a clean consistent snapshot.
            if (vif.c0_grant || vif.c1_grant) begin

                bus_transaction req_tx, cmp_tx;

                // ─── Snapshot all request-phase signals NOW ───────────
                // cid: which core was granted this cycle
                bit          cid     = vif.c1_grant ? 1'b1 : 1'b0;

                logic [31:0] r_addr  = cid ? vif.c1_addr    : vif.c0_addr;
                logic        r_rd    = cid ? vif.c1_busRd    : vif.c0_busRd;
                logic        r_rdx   = cid ? vif.c1_busRdX   : vif.c0_busRdX;
                logic        r_upgr  = cid ? vif.c1_busUpgr  : vif.c0_busUpgr;

                // Snoop is sent to the PEER (opposite core).
                // shared_bus.v sets peer_snoop_valid on the same cycle as grant.
                // Read it here before it deasserts next cycle.
                logic        sn_valid, sn_inval;
                logic [31:0] sn_addr;

                if (cid == 0) begin
                    // C0 requested → snoop sent to C1
                    sn_valid = vif.c1_snoop_valid;
                    sn_inval = vif.c1_snoop_invalidate;
                    sn_addr  = vif.c1_snoop_addr;
                end else begin
                    // C1 requested → snoop sent to C0
                    sn_valid = vif.c0_snoop_valid;
                    sn_inval = vif.c0_snoop_invalidate;
                    sn_addr  = vif.c0_snoop_addr;
                end

                // ─── Build and send REQUEST-phase transaction ─────────
                req_tx = bus_transaction::type_id::create("req_tx", this);
                req_tx.core_id          = cid;
                req_tx.addr             = r_addr;
                req_tx.busRd            = r_rd;
                req_tx.busRdX           = r_rdx;
                req_tx.busUpgr          = r_upgr;
                req_tx.grant            = 1;                   // always 1 — trigger is grant
                req_tx.bus_busy         = vif.bus_busy;
                req_tx.snoop_valid      = sn_valid;
                req_tx.snoop_invalidate = sn_inval;
                req_tx.snoop_addr       = sn_valid ? sn_addr : r_addr;

                ap.write(req_tx);

                // ─── Build completion-phase transaction accumulator ───
                cmp_tx = bus_transaction::type_id::create("cmp_tx", this);
                cmp_tx.core_id          = cid;
                cmp_tx.addr             = r_addr;
                cmp_tx.busRd            = 0;
                cmp_tx.busRdX           = 0;
                cmp_tx.busUpgr          = 0;
                cmp_tx.grant            = 0;

                // Pre-load snoop if already seen at grant edge
                cmp_tx.snoop_valid      = sn_valid;
                cmp_tx.snoop_invalidate = sn_inval;
                cmp_tx.snoop_addr       = sn_valid ? sn_addr : 32'h0;

                // ─── Fork: wait for supply + data_valid ──────────────
                // This runs in parallel so the outer loop can catch the
                // next grant without waiting for L2 (up to 100 cycles).
                fork
                    begin : completion_watcher
                        forever begin
                            @(posedge vif.clk);

                            // Latch snoop if it fires on a later cycle (unusual
                            // but possible if bus has a delay-slot implementation)
                            if (!cmp_tx.snoop_valid) begin
                                if (cid == 0 && vif.c1_snoop_valid) begin
                                    cmp_tx.snoop_valid      = 1;
                                    cmp_tx.snoop_invalidate = vif.c1_snoop_invalidate;
                                    cmp_tx.snoop_addr       = vif.c1_snoop_addr;
                                end else if (cid == 1 && vif.c0_snoop_valid) begin
                                    cmp_tx.snoop_valid      = 1;
                                    cmp_tx.snoop_invalidate = vif.c0_snoop_invalidate;
                                    cmp_tx.snoop_addr       = vif.c0_snoop_addr;
                                end
                            end

                            // Latch supply when peer cache responds.
                            // supply_valid is driven 1 cycle after snoop_valid
                            // by the snooped cache (it needed a clock to look up).
                            if (!cmp_tx.supply_valid) begin
                                if (cid == 0 && vif.c1_supply_valid) begin
                                    cmp_tx.supply_valid = 1;
                                    cmp_tx.supply_data  = vif.c1_supply_data;
                                    cmp_tx.supply_addr  = vif.c1_supply_addr;
                                end else if (cid == 1 && vif.c0_supply_valid) begin
                                    cmp_tx.supply_valid = 1;
                                    cmp_tx.supply_data  = vif.c0_supply_data;
                                    cmp_tx.supply_addr  = vif.c0_supply_addr;
                                end
                            end

                            // Completion: bus_data_valid pulses when the
                            // bus delivers data to the requesting core
                            // (either from peer supply or from L2/DRAM)
                            if (cid == 0 && vif.c0_bus_data_valid) begin
                                cmp_tx.bus_data       = vif.c0_bus_data;
                                cmp_tx.bus_data_valid = 1;
                                cmp_tx.shared         = vif.c0_shared;
                                cmp_tx.bus_busy       = vif.bus_busy;
                                ap.write(cmp_tx);
                                break;
                            end else if (cid == 1 && vif.c1_bus_data_valid) begin
                                cmp_tx.bus_data       = vif.c1_bus_data;
                                cmp_tx.bus_data_valid = 1;
                                cmp_tx.shared         = vif.c1_shared;
                                cmp_tx.bus_busy       = vif.bus_busy;
                                ap.write(cmp_tx);
                                break;
                            end
                        end
                    end : completion_watcher
                join_none

            end // if grant
        end // forever
    endtask

endclass

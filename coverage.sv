import uvm_pkg::*;
`include "uvm_macros.svh"

// ============================================================
// bus_coverage — Functional Coverage Collector
//
// EDA Playground / Xcelium note:
//   Covergroups inside classes require per_instance=1 so the
//   simulator tracks each instantiation independently.
//   The type_option.merge_instances=1 rolls them into the
//   overall type-level bucket that tools like imc/vManager read.
//   No external xrun flags needed — all options are inline.
// ============================================================

class bus_coverage extends uvm_subscriber #(bus_transaction);

    `uvm_component_utils(bus_coverage)

    // ----------------------------------------------------------
    // Local state mirrors — replicate scoreboard model so
    // coverage can independently compute prev/curr state
    // ----------------------------------------------------------
    typedef enum logic [2:0] { I_M, S_M, E_M, O_M, M_M } moesi_e;
    typedef enum logic [2:0] { I_A, SC_A, SD_A, UC_A, UD_A } ace_e;
    typedef int addr_t;

    moesi_e c0_moesi_prev, c0_moesi_curr;
    moesi_e c1_moesi_prev, c1_moesi_curr;
    ace_e   c0_ace_prev,   c0_ace_curr;
    ace_e   c1_ace_prev,   c1_ace_curr;

    // Match scoreboard phasing: queue request and merge snoop/supply/response.
    bus_transaction pending_tx [addr_t][$];

    // Sample variables — loaded once per write() call
    bit          sv_core_id;
    bit          sv_busRd, sv_busRdX, sv_busUpgr;
    bit          sv_snoop_valid, sv_snoop_inval;
    bit          sv_supply_valid;
    bit          sv_shared;
    logic [31:0] sv_addr;
    moesi_e      sv_req_moesi_prev, sv_req_moesi_curr;
    moesi_e      sv_pee_moesi_prev, sv_pee_moesi_curr;
    ace_e        sv_req_ace_prev,   sv_req_ace_curr;
    ace_e        sv_pee_ace_prev,   sv_pee_ace_curr;

    // ----------------------------------------------------------
    // CG 1: Bus Operation Type × Core ID
    // ----------------------------------------------------------
    covergroup cg_bus_op;
        option.per_instance = 1;
        option.comment      = "Bus op type cross core ID";

        cp_op: coverpoint (sv_busRd | (sv_busRdX << 1) | (sv_busUpgr << 2)) {
            bins busRd   = {3'b001};
            bins busRdX  = {3'b010};
            bins busUpgr = {3'b100};
        }
        cp_core: coverpoint sv_core_id {
            bins core0 = {1'b0};
            bins core1 = {1'b1};
        }
        cx_op_core: cross cp_op, cp_core;
    endgroup

    // ----------------------------------------------------------
    // CG 2: MOESI State Reached
    // ----------------------------------------------------------
    covergroup cg_moesi_state;
        option.per_instance = 1;
        option.comment      = "MOESI state reached by requester and peer";

        cp_req: coverpoint sv_req_moesi_curr {
            bins st_I = {I_M};
            bins st_S = {S_M};
            bins st_E = {E_M};
            bins st_O = {O_M};
            bins st_M = {M_M};
        }
        cp_pee: coverpoint sv_pee_moesi_curr {
            bins st_I = {I_M};
            bins st_S = {S_M};
            bins st_E = {E_M};
            bins st_O = {O_M};
            bins st_M = {M_M};
        }
        cp_core: coverpoint sv_core_id {
            bins core0 = {1'b0};
            bins core1 = {1'b1};
        }
        cx_core_req: cross cp_core, cp_req;
    endgroup

    // ----------------------------------------------------------
    // CG 3: ACE State Reached
    // ----------------------------------------------------------
    covergroup cg_ace_state;
        option.per_instance = 1;
        option.comment      = "ACE state reached by requester and peer";

        cp_req: coverpoint sv_req_ace_curr {
            bins st_I   = {I_A};
            bins st_SC  = {SC_A};
            bins st_SD  = {SD_A};
            bins st_UC  = {UC_A};
            bins st_UD  = {UD_A};
        }
        cp_pee: coverpoint sv_pee_ace_curr {
            bins st_I   = {I_A};
            bins st_SC  = {SC_A};
            bins st_SD  = {SD_A};
            bins st_UC  = {UC_A};
            bins st_UD  = {UD_A};
        }
        cp_core: coverpoint sv_core_id {
            bins core0 = {1'b0};
            bins core1 = {1'b1};
        }
        cx_core_req: cross cp_core, cp_req;
    endgroup

    // ----------------------------------------------------------
    // CG 4: MOESI Transition Arcs (requester side)
    // Encoding: {prev[2:0], next[2:0]} — 6 bits total
    // I=000 S=001 E=010 O=011 M=100  (matches moesi_e encoding)
    // ----------------------------------------------------------
    covergroup cg_moesi_trans;
        option.per_instance = 1;
        option.comment      = "Legal MOESI state transition arcs";

        cp_trans: coverpoint {sv_req_moesi_prev, sv_req_moesi_curr} {
            bins I_to_E  = {6'b000_010};  // cold read, exclusive
            bins I_to_S  = {6'b000_001};  // cold read, shared
            bins I_to_M  = {6'b000_100};  // cold write (BusRdX)
            bins S_to_M  = {6'b001_100};  // upgrade (BusUpgr or BusRdX)
            bins S_to_I  = {6'b001_000};  // invalidated by peer write
            bins E_to_M  = {6'b010_100};  // silent upgrade or BusRdX
            bins E_to_S  = {6'b010_001};  // peer reads, forced shared
            bins E_to_I  = {6'b010_000};  // invalidated by peer BusRdX
            bins O_to_M  = {6'b011_100};  // owner upgrades via BusUpgr
            bins O_to_I  = {6'b011_000};  // evicted by peer BusRdX
            bins M_to_O  = {6'b100_011};  // peer reads dirty, M→O supply
            bins M_to_I  = {6'b100_000};  // evicted by peer BusRdX
        }
    endgroup

    // ----------------------------------------------------------
    // CG 5: ACE Transition Arcs (requester side)
    // I_ACE=000 SC=001 SD=010 UC=011 UD=100
    // ----------------------------------------------------------
    covergroup cg_ace_trans;
        option.per_instance = 1;
        option.comment      = "Legal ACE state transition arcs";

        cp_trans: coverpoint {sv_req_ace_prev, sv_req_ace_curr} {
            bins I_to_UC  = {6'b000_011};  // exclusive read
            bins I_to_SC  = {6'b000_001};  // shared read
            bins I_to_UD  = {6'b000_100};  // write miss
            bins UC_to_UD = {6'b011_100};  // write after exclusive read
            bins UC_to_SC = {6'b011_001};  // peer reads, shared
            bins UC_to_I  = {6'b011_000};  // invalidated
            bins SC_to_UD = {6'b001_100};  // upgrade
            bins SC_to_I  = {6'b001_000};  // invalidated
            bins UD_to_SD = {6'b100_010};  // peer reads dirty
            bins UD_to_I  = {6'b100_000};  // evicted by peer write
            bins SD_to_UD = {6'b010_100};  // owner re-upgrades
            bins SD_to_I  = {6'b010_000};  // invalidated
        }
    endgroup

    // ----------------------------------------------------------
    // CG 6: Snoop behaviour (valid × inval × op type)
    // ----------------------------------------------------------
    covergroup cg_snoop;
        option.per_instance = 1;
        option.comment      = "Snoop signal combinations per operation";

        cp_snoop_valid: coverpoint sv_snoop_valid {
            bins no_snoop = {1'b0};
            bins snooped  = {1'b1};
        }
        cp_snoop_inval: coverpoint sv_snoop_inval {
            bins no_inval  = {1'b0};
            bins inval_set = {1'b1};
        }
        cp_op: coverpoint (sv_busRd | (sv_busRdX << 1) | (sv_busUpgr << 2)) {
            bins busRd   = {3'b001};
            bins busRdX  = {3'b010};
            bins busUpgr = {3'b100};
        }
        cx_snoop_inval:  cross cp_snoop_valid, cp_snoop_inval;
        cx_op_snoop:     cross cp_op, cp_snoop_valid;
    endgroup

    // ----------------------------------------------------------
    // CG 7: Supply Valid per Operation
    // ----------------------------------------------------------
    covergroup cg_supply;
        option.per_instance = 1;
        option.comment      = "Supply present or absent per operation type";

        cp_supply: coverpoint sv_supply_valid {
            bins no_supply  = {1'b0};
            bins has_supply = {1'b1};
        }
        cp_op: coverpoint (sv_busRd | (sv_busRdX << 1) | (sv_busUpgr << 2)) {
            bins busRd   = {3'b001};
            bins busRdX  = {3'b010};
            bins busUpgr = {3'b100};
        }
        cx_supply_op: cross cp_supply, cp_op;
    endgroup

    // ----------------------------------------------------------
    // CG 8: Shared Flag per Core
    // ----------------------------------------------------------
    covergroup cg_shared;
        option.per_instance = 1;
        option.comment      = "Shared flag (exclusive vs shared response) per core";

        cp_shared: coverpoint sv_shared {
            bins not_shared = {1'b0};
            bins shared_set = {1'b1};
        }
        cp_core: coverpoint sv_core_id {
            bins core0 = {1'b0};
            bins core1 = {1'b1};
        }
        cx_shared_core: cross cp_shared, cp_core;
    endgroup

    // ----------------------------------------------------------
    // CG 9: Operation × Address Bucket
    // ----------------------------------------------------------
    covergroup cg_cross_op_addr;
        option.per_instance = 1;
        option.comment      = "Op type exercised across address regions";

        cp_op: coverpoint (sv_busRd | (sv_busRdX << 1) | (sv_busUpgr << 2)) {
            bins busRd   = {3'b001};
            bins busRdX  = {3'b010};
            bins busUpgr = {3'b100};
        }
        cp_addr: coverpoint sv_addr[5:2] {
            bins lo_range  = {[4'h0 : 4'h3]};   // 0x00 – 0x0F
            bins mid_range = {[4'h4 : 4'h7]};   // 0x10 – 0x1F
            bins hi_range  = {[4'h8 : 4'hB]};   // 0x20 – 0x2F
            bins top_range = {[4'hC : 4'hF]};   // 0x30 – 0x3F
        }
        cx_op_addr: cross cp_op, cp_addr;
    endgroup

    // ----------------------------------------------------------
    // CG 10: MOESI × ACE Protocol Alignment
    // Checks every legal MOESI↔ACE pair is observed.
    // ----------------------------------------------------------
    covergroup cg_cross_proto;
        option.per_instance = 1;
        option.comment      = "MOESI and ACE state alignment (legal pairs)";

        cp_moesi: coverpoint sv_req_moesi_curr {
            bins st_I = {I_M};
            bins st_S = {S_M};
            bins st_E = {E_M};
            bins st_O = {O_M};
            bins st_M = {M_M};
        }
        cp_ace: coverpoint sv_req_ace_curr {
            bins st_I  = {I_A};
            bins st_SC = {SC_A};
            bins st_SD = {SD_A};
            bins st_UC = {UC_A};
            bins st_UD = {UD_A};
        }
        // Only the five legal mappings matter
        cx_proto: cross cp_moesi, cp_ace {
            bins I_I_ACE = binsof(cp_moesi.st_I) && binsof(cp_ace.st_I);
            bins S_SC    = binsof(cp_moesi.st_S) && binsof(cp_ace.st_SC);
            bins E_UC    = binsof(cp_moesi.st_E) && binsof(cp_ace.st_UC);
            bins O_SD    = binsof(cp_moesi.st_O) && binsof(cp_ace.st_SD);
            bins M_UD    = binsof(cp_moesi.st_M) && binsof(cp_ace.st_UD);
        }
    endgroup

    // ----------------------------------------------------------
    // Constructor — instantiate all covergroups
    // ----------------------------------------------------------
    function new(string name, uvm_component parent);
        super.new(name, parent);

        // Start mirrors in Invalid so first-request transitions are counted deterministically.
        c0_moesi_prev = I_M;
        c0_moesi_curr = I_M;
        c1_moesi_prev = I_M;
        c1_moesi_curr = I_M;
        c0_ace_prev   = I_A;
        c0_ace_curr   = I_A;
        c1_ace_prev   = I_A;
        c1_ace_curr   = I_A;

        cg_bus_op        = new();
        cg_moesi_state   = new();
        cg_ace_state     = new();
        cg_moesi_trans   = new();
        cg_ace_trans     = new();
        cg_snoop         = new();
        cg_supply        = new();
        cg_shared        = new();
        cg_cross_op_addr = new();
        cg_cross_proto   = new();
    endfunction

    // ----------------------------------------------------------
    // write() — called by analysis port on every transaction
    // ----------------------------------------------------------
    function void sample_complete_tx(bus_transaction t);

        // ── Save previous states ─────────────────────────────
        c0_moesi_prev = c0_moesi_curr;
        c1_moesi_prev = c1_moesi_curr;
        c0_ace_prev   = c0_ace_curr;
        c1_ace_prev   = c1_ace_curr;

        // ── Update MOESI mirror ──────────────────────────────
        begin
            moesi_e s0 = c0_moesi_curr;
            moesi_e s1 = c1_moesi_curr;

            if (t.busRdX) begin
                if (t.core_id == 0) begin s0 = M_M; s1 = I_M; end
                else                begin s1 = M_M; s0 = I_M; end
            end
            else if (t.busRd) begin
                if (t.shared) begin
                    if (t.core_id == 0) begin
                        s0 = S_M;
                        if (c1_moesi_curr == M_M) s1 = O_M;
                        else if (c1_moesi_curr == E_M) s1 = S_M;
                    end else begin
                        s1 = S_M;
                        if (c0_moesi_curr == M_M) s0 = O_M;
                        else if (c0_moesi_curr == E_M) s0 = S_M;
                    end
                end else begin
                    if (t.core_id == 0) s0 = E_M; else s1 = E_M;
                end
            end
            else if (t.busUpgr) begin
                if (t.core_id == 0) begin s0 = M_M; s1 = I_M; end
                else                begin s1 = M_M; s0 = I_M; end
            end

            c0_moesi_curr = s0;
            c1_moesi_curr = s1;
        end

        // ── Update ACE mirror ────────────────────────────────
        begin
            ace_e s0 = c0_ace_curr;
            ace_e s1 = c1_ace_curr;

            if (t.busRdX || t.busUpgr) begin
                if (t.core_id == 0) begin s0 = UD_A; s1 = I_A; end
                else                begin s1 = UD_A; s0 = I_A; end
            end
            else if (t.busRd) begin
                if (t.shared) begin
                    if (t.core_id == 0) begin
                        s0 = SC_A;
                        if (c1_ace_curr == UD_A) s1 = SD_A;
                        else if (c1_ace_curr == UC_A) s1 = SC_A;
                    end else begin
                        s1 = SC_A;
                        if (c0_ace_curr == UD_A) s0 = SD_A;
                        else if (c0_ace_curr == UC_A) s0 = SC_A;
                    end
                end else begin
                    if (t.core_id == 0) s0 = UC_A; else s1 = UC_A;
                end
            end

            c0_ace_curr = s0;
            c1_ace_curr = s1;
        end

        // ── Load sample variables ────────────────────────────
        sv_core_id      = t.core_id;
        sv_busRd        = t.busRd;
        sv_busRdX       = t.busRdX;
        sv_busUpgr      = t.busUpgr;
        sv_snoop_valid  = t.snoop_valid;
        sv_snoop_inval  = t.snoop_invalidate;
        sv_supply_valid = t.supply_valid;
        sv_shared       = t.shared;
        sv_addr         = t.addr;

        if (t.core_id == 0) begin
            sv_req_moesi_prev = c0_moesi_prev;
            sv_req_moesi_curr = c0_moesi_curr;
            sv_pee_moesi_prev = c1_moesi_prev;
            sv_pee_moesi_curr = c1_moesi_curr;
            sv_req_ace_prev   = c0_ace_prev;
            sv_req_ace_curr   = c0_ace_curr;
            sv_pee_ace_prev   = c1_ace_prev;
            sv_pee_ace_curr   = c1_ace_curr;
        end else begin
            sv_req_moesi_prev = c1_moesi_prev;
            sv_req_moesi_curr = c1_moesi_curr;
            sv_pee_moesi_prev = c0_moesi_prev;
            sv_pee_moesi_curr = c0_moesi_curr;
            sv_req_ace_prev   = c1_ace_prev;
            sv_req_ace_curr   = c1_ace_curr;
            sv_pee_ace_prev   = c0_ace_prev;
            sv_pee_ace_curr   = c0_ace_curr;
        end

        // ── Sample all covergroups ───────────────────────────
        cg_bus_op.sample();
        cg_moesi_state.sample();
        cg_ace_state.sample();
        cg_moesi_trans.sample();
        cg_ace_trans.sample();
        cg_snoop.sample();
        cg_supply.sample();
        cg_shared.sample();
        cg_cross_op_addr.sample();
        cg_cross_proto.sample();

    endfunction

    function void write(bus_transaction t);

        addr_t a = t.addr;
        bit is_request = (t.busRd || t.busRdX || t.busUpgr);

        if (is_request) begin
            // Ignore malformed requests that carry multiple request ops.
            if ((t.busRd + t.busRdX + t.busUpgr) != 1)
                return;

            pending_tx[a].push_back(t);
            return;
        end

        if (pending_tx.exists(a) && pending_tx[a].size() > 0) begin
            bus_transaction tr = pending_tx[a][0];

            if (t.snoop_valid) begin
                tr.snoop_valid      = 1;
                tr.snoop_invalidate = t.snoop_invalidate;
                tr.snoop_addr       = t.snoop_addr;
            end

            if (t.supply_valid) begin
                tr.supply_valid = 1;
                tr.supply_data  = t.supply_data;
            end

            if (t.bus_data_valid) begin
                tr.bus_data_valid = 1;
                tr.bus_data       = t.bus_data;
                tr.shared         = t.shared;

                pending_tx[a].pop_front();
                sample_complete_tx(tr);
            end
        end

    endfunction

    // ----------------------------------------------------------
    // report_phase — print per-group and aggregate coverage %
    // Uses $get_coverage() which works without external flags
    // ----------------------------------------------------------
    function void report_phase(uvm_phase phase);
        real cov_bus_op, cov_moesi_st, cov_ace_st, cov_moesi_tr,
             cov_ace_tr, cov_snoop, cov_supply, cov_shared,
             cov_op_addr, cov_proto, cov_aggregate;

        cov_bus_op    = cg_bus_op.get_coverage();
        cov_moesi_st  = cg_moesi_state.get_coverage();
        cov_ace_st    = cg_ace_state.get_coverage();
        cov_moesi_tr  = cg_moesi_trans.get_coverage();
        cov_ace_tr    = cg_ace_trans.get_coverage();
        cov_snoop     = cg_snoop.get_coverage();
        cov_supply    = cg_supply.get_coverage();
        cov_shared    = cg_shared.get_coverage();
        cov_op_addr   = cg_cross_op_addr.get_coverage();
        cov_proto     = cg_cross_proto.get_coverage();

        cov_aggregate = (cov_bus_op + cov_moesi_st + cov_ace_st +
                         cov_moesi_tr + cov_ace_tr + cov_snoop +
                         cov_supply + cov_shared + cov_op_addr +
                         cov_proto) / 10.0;

        `uvm_info("COV", "============================================", UVM_LOW)
        `uvm_info("COV", "   FUNCTIONAL COVERAGE SUMMARY",             UVM_LOW)
        `uvm_info("COV", "============================================", UVM_LOW)
        `uvm_info("COV", $sformatf("  cg_bus_op        : %0.2f%%", cov_bus_op),   UVM_LOW)
        `uvm_info("COV", $sformatf("  cg_moesi_state   : %0.2f%%", cov_moesi_st), UVM_LOW)
        `uvm_info("COV", $sformatf("  cg_ace_state     : %0.2f%%", cov_ace_st),   UVM_LOW)
        `uvm_info("COV", $sformatf("  cg_moesi_trans   : %0.2f%%", cov_moesi_tr), UVM_LOW)
        `uvm_info("COV", $sformatf("  cg_ace_trans     : %0.2f%%", cov_ace_tr),   UVM_LOW)
        `uvm_info("COV", $sformatf("  cg_snoop         : %0.2f%%", cov_snoop),    UVM_LOW)
        `uvm_info("COV", $sformatf("  cg_supply        : %0.2f%%", cov_supply),   UVM_LOW)
        `uvm_info("COV", $sformatf("  cg_shared        : %0.2f%%", cov_shared),   UVM_LOW)
        `uvm_info("COV", $sformatf("  cg_cross_op_addr : %0.2f%%", cov_op_addr),  UVM_LOW)
        `uvm_info("COV", $sformatf("  cg_cross_proto   : %0.2f%%", cov_proto),    UVM_LOW)
        `uvm_info("COV", "--------------------------------------------", UVM_LOW)
        `uvm_info("COV", $sformatf("  AGGREGATE         : %0.2f%%", cov_aggregate),UVM_LOW)
        `uvm_info("COV", "============================================", UVM_LOW)

        if (cov_aggregate < 80.0)
            `uvm_warning("COV_WARN",
                $sformatf("Coverage below 80%% target (got %0.2f%%)", cov_aggregate))
        else
            `uvm_info("COV_PASS",
                $sformatf("Coverage target met: %0.2f%%", cov_aggregate), UVM_LOW)
    endfunction

endclass
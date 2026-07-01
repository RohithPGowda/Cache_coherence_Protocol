import uvm_pkg::*;
`include "uvm_macros.svh"

// ============================================================
// base_test — PHANTOM Coherence Demo
//
// Runs ALL coherence sequences in a structured order so the
// scoreboard sees every MOESI and ACE state transition:
//
//   Phase 1:  seq_read_miss          → I→E (both cores, exclusive reads)
//   Phase 2:  seq_write_miss         → I→M (BusRdX, peer invalidated)
//   Phase 3:  seq_moesi_owned        → M→O (peer reads M line → O+S)
//   Phase 4:  seq_upgrade            → S→M (BusUpgr, no refetch)
//   Phase 5:  seq_shared_read        → I→S (two cores, shared=1)
//   Phase 6:  seq_ace_trigger        → BusRdX×12 → write_cnt > WRITE_HIGH → ACE
//   Phase 7:  seq_stress×3           → 60 randomised txns across 0x0/0x4/0x8/0xC
//   Phase 8:  seq_exclusive_to_mod   → E→M (same core cold-read then write)
//   Phase 9:  seq_owned_upgrade      → O→M (BusUpgr from Owned state)
//   Phase 10: seq_c1_upgrade         → S→M (C1-side symmetric upgrade)
//   Phase 11: seq_war_hazard         → WAR: peer steals M from shared S
//   Phase 12: seq_ping_pong          → M alternates between cores ×6
//   Phase 13: seq_multi_addr         → 6 independent address state machines
//   Phase 14: seq_ace_boundary       → WRITE_HIGH boundary + post-switch read
//   Phase 15: seq_upgrade_stress     → BusUpgr-heavy 30 TX directed stress
//   Phase 16: seq_wide_stress        → 40 TX across 16 addresses
//   Phase 17: Final IMEM window      → sustained DRAM-driven coherence traffic
//   Phase 18: Final stress×3         → 60 TX closing burst
//
// Coverage goals added by new phases:
//   E→M transition                  (Phase 8)
//   O→M via BusUpgr                 (Phase 9)
//   Symmetric C1 upgrade path       (Phase 10)
//   WAR hazard / S→I eviction       (Phase 11)
//   Rapid M↔I cycling               (Phase 12)
//   Multi-address isolation         (Phase 13)
//   ACE threshold boundary          (Phase 14)
//   Upgrade-dominated traffic       (Phase 15)
//   Wide address space              (Phase 16)
//
// Total deterministic TX: 2+2+2+3+2+12+2+3+3+3+12+18+18+12+30+40 = 164+
// Total random TX: 60 (Phase 7) + 30 (Phase 15) + 40 (Phase 16) + 60 (Phase 18) = 190
// Expected scoreboard total: 300+ transactions, 0 violations
// ============================================================

class base_test extends uvm_test;

    `uvm_component_utils(base_test)

    bus_env env;
    int protocol_mode = 2;  // DUAL: track both MOESI and ACE

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = bus_env::type_id::create("env", this);
        uvm_config_db#(int)::set(this, "env.sb", "protocol_mode", protocol_mode);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);

        // Let reset complete
        #100;

        // ----------------------------------------------------------
        // ORDER 1: CONSTRAINED-DRIVEN RANDOMIZATION
        // ----------------------------------------------------------

        `uvm_info("TEST", "=== CR-1: Rapid State Cycling (constrained-random) ===", UVM_LOW)
        begin
            seq_rapid_state_cycling s = seq_rapid_state_cycling::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #1000;

        `uvm_info("TEST", "=== CR-2: BusRdX-Heavy Constrained Random (30 TX) ===", UVM_LOW)
        begin
            seq_upgrade_stress s = seq_upgrade_stress::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #1000;

        `uvm_info("TEST", "=== CR-3: Wide Address Constrained Random (40 TX) ===", UVM_LOW)
        begin
            seq_wide_stress s = seq_wide_stress::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #1000;

        `uvm_info("TEST", "=== CR-4: Baseline Random Mix (20 TX) ===", UVM_LOW)
        begin
            seq_stress s = seq_stress::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #1000;

        // ----------------------------------------------------------
        // ORDER 2: DIRECTED TEST CASES
        // ----------------------------------------------------------

        `uvm_info("TEST", "=== D-1: Read Miss (I->E) ===", UVM_LOW)
        begin
            seq_read_miss s = seq_read_miss::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-2: Write Miss (I->M) ===", UVM_LOW)
        begin
            seq_write_miss s = seq_write_miss::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-3: MOESI Owned (M->O) ===", UVM_LOW)
        begin
            seq_moesi_owned s = seq_moesi_owned::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-4: Upgrade (S->M via BusRdX) ===", UVM_LOW)
        begin
            seq_upgrade s = seq_upgrade::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-5: Shared Read (I->S) ===", UVM_LOW)
        begin
            seq_shared_read s = seq_shared_read::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-6: ACE Trigger (write_cnt > WRITE_HIGH) ===", UVM_LOW)
        begin
            seq_ace_trigger s = seq_ace_trigger::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-7: Exclusive-to-Modified (E->M) ===", UVM_LOW)
        begin
            seq_exclusive_to_modified s = seq_exclusive_to_modified::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-8: Owned Upgrade (O->M via BusRdX) ===", UVM_LOW)
        begin
            seq_owned_upgrade s = seq_owned_upgrade::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-9: C1 Symmetric Upgrade (S->M core1) ===", UVM_LOW)
        begin
            seq_c1_upgrade s = seq_c1_upgrade::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-10: WAR Hazard ===", UVM_LOW)
        begin
            seq_war_hazard s = seq_war_hazard::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-11: M Ping-Pong ===", UVM_LOW)
        begin
            seq_ping_pong s = seq_ping_pong::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-12: Multi-Address Interleave ===", UVM_LOW)
        begin
            seq_multi_addr s = seq_multi_addr::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-13: ACE Threshold Boundary ===", UVM_LOW)
        begin
            seq_ace_boundary s = seq_ace_boundary::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-14: E->S Transition ===", UVM_LOW)
        begin
            seq_exclusive_to_shared s = seq_exclusive_to_shared::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-15: E->I Invalidation ===", UVM_LOW)
        begin
            seq_exclusive_invalidate s = seq_exclusive_invalidate::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-16: O->S/O Shared Read ===", UVM_LOW)
        begin
            seq_owned_shared_read s = seq_owned_shared_read::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-17: O->I Invalidation ===", UVM_LOW)
        begin
            seq_owned_invalidate s = seq_owned_invalidate::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-18: M Ownership Transfer ===", UVM_LOW)
        begin
            seq_modified_to_shared s = seq_modified_to_shared::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-19: ACE State Coverage ===", UVM_LOW)
        begin
            seq_ace_state_coverage s = seq_ace_state_coverage::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-20: Cross-Protocol Verification ===", UVM_LOW)
        begin
            seq_cross_protocol s = seq_cross_protocol::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-21: Transition Closure ===", UVM_LOW)
        begin
            seq_transition_closure s = seq_transition_closure::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        `uvm_info("TEST", "=== D-22: Transition Closure Repeat ===", UVM_LOW)
        begin
            seq_transition_closure s = seq_transition_closure::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #500;

        // ----------------------------------------------------------
        // ORDER 3: STRESS CASES
        // ----------------------------------------------------------

        `uvm_info("TEST", "=== S-1: Wide Stress Repeat (40 TX) ===", UVM_LOW)
        begin
            seq_wide_stress s = seq_wide_stress::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #1000;

        `uvm_info("TEST", "=== S-2: Extended IMEM-driven stress window ===", UVM_LOW)
        #50000;

        `uvm_info("TEST", "=== S-3: Final Stress (5x20 TX) ===", UVM_LOW)
        repeat(5) begin
            seq_stress s = seq_stress::type_id::create("s");
            s.start(env.agent.sqr);
            #500;
        end

        `uvm_info("TEST", "=== S-4: Final BusRdX-Heavy Stress (30 TX) ===", UVM_LOW)
        begin
            seq_upgrade_stress s = seq_upgrade_stress::type_id::create("s");
            s.start(env.agent.sqr);
        end
        #1000;

        `uvm_info("TEST", "All sequences complete", UVM_LOW)
        phase.drop_objection(this);
    endtask

endclass
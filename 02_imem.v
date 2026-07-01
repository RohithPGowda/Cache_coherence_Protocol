`ifndef IMEM_V
`define IMEM_V

// ============================================================
// PHANTOM Coherence Program — ROBUST VERSION
//
// Designed for multicore race conditions:
// - Does NOT assume ordering
// - Guarantees bus traffic regardless of who runs first
// - Covers MOESI + ACE reliably
// ============================================================

module imem (
    input  wire [31:0] pc,
    output reg  [31:0] instr
);

    always @(*) begin
        case (pc[31:2])

        // =========================================
        // INIT
        // =========================================
        0: instr = 32'h0AB00093; // addi x1, x0, 171

        // =========================================
        // PATTERN 1: FORCE WRITE OWNERSHIP (0x8)
        // Always creates BusRdX regardless of state
        // =========================================
        1: instr = 32'h00102423; // sw x1, 8(x0)

        // =========================================
        // PATTERN 2: PEER INTERACTION (0x8)
        // If other core has M → supply
        // If not → DRAM
        // =========================================
        2: instr = 32'h00802103; // lw x2, 8(x0)

        // =========================================
        // PATTERN 3: WRITE AGAIN → INVALIDATION
        // =========================================
        3: instr = 32'h00102423; // sw x1, 8(x0)

        // =========================================
        // PATTERN 4: SHARED READ REGION (0x0)
        // Always leads to S eventually
        // =========================================
        4: instr = 32'h00002183; // lw x3, 0(x0)
        5: instr = 32'h00002203; // lw x4, 0(x0)

        // =========================================
        // PATTERN 5: UPGRADE (S → M)
        // Guaranteed after shared read
        // =========================================
        6: instr = 32'h00102023; // sw x1, 0(x0)

        // =========================================
        // PATTERN 6: FALSE SHARING (0x4)
        // Alternating read/write creates invalidations
        // =========================================
        7: instr = 32'h00102223; // sw x1, 4(x0)
        8: instr = 32'h00402103; // lw x2, 4(x0)

        // =========================================
        // PATTERN 7: ACE PRIVATE STREAM (0x100)
        // =========================================
        9:  instr = 32'h10102023;
        10: instr = 32'h10102023;
        11: instr = 32'h10102023;
        12: instr = 32'h10102023;
        13: instr = 32'h10102023;
        14: instr = 32'h10102023;
        15: instr = 32'h10102023;
        16: instr = 32'h10102023;
        17: instr = 32'h10102023;
        18: instr = 32'h10102023; // ACE trigger

        // =========================================
        // LOOP
        // =========================================
        19: instr = 32'hFB9FF06F; // jal x0, -72

        default: instr = 32'h00000013;

        endcase
    end

endmodule

`endif
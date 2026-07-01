`ifndef PC_V
`define PC_V
// ============================================================
// Module 1: Program Counter (PC)
// RISC-V Single-Cycle Core — Stall-Aware Version
// ============================================================
// Added: cache_ready input
//   - When cache_ready = 1 : PC updates normally (hit or no memory op)
//   - When cache_ready = 0 : PC freezes (L1 cache miss, waiting for L2)
//
// This is the ONLY change from the original pc.v.
// Everything else in the core is untouched.
// ============================================================

module pc (
    input  wire        clk,
    input  wire        rst,          // Active-high synchronous reset
    input  wire        pc_src,       // 1 = load next_pc, 0 = PC+4
    input  wire [31:0] next_pc,      // Branch or jump target address
    input  wire        cache_ready,  // NEW: 0 = stall (cache miss in progress)
    output reg  [31:0] pc_out        // Current PC sent to IMEM
);

    always @(posedge clk) begin
        if (rst)
            pc_out <= 32'h0000_0000;   // Reset to address 0
        else if (cache_ready) begin    // Only advance when cache is ready
            if (pc_src)
                pc_out <= next_pc;     // Branch / Jump taken
            else
                pc_out <= pc_out + 32'd4; // Normal: next instruction
        end
        // else: cache_ready = 0 → PC holds its value (stall)
    end

endmodule
`endif

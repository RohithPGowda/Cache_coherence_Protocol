`ifndef DRAM_MODEL_V
`define DRAM_MODEL_V

`timescale 1ns/1ps

// ============================================================
// DRAM Model — PHANTOM Project
//
// FIXES:
//  1. Init pattern changed from 0xDEAD_0000|i to 0xCAFE_xxxx
//     where xxxx encodes the word index in hex — this makes
//     every address return a UNIQUE, READABLE value:
//       addr 0x000 (idx 0)  -> 0xCAFE_0000   (C1 BusRd shared line)
//       addr 0x004 (idx 1)  -> 0xCAFE_0001   (C1 BusRd shared line)
//       addr 0x008 (idx 2)  -> 0xCAFE_0002   (MOESI Owned / snoop supply)
//       addr 0x100 (idx 64) -> 0xCAFE_0040   (C0 write-heavy ACE line)
//     After C0 writes+evicts 0x100, DRAM stores the written value
//     so the next L2 fill returns updated data — supply_data
//     changes across simulation rounds, proving the coherence
//     protocol is actually moving modified data.
//
//  2. LATENCY reduced from 100 to 8 cycles so the UVM
//     observation window sees many more completed transactions
//     within the same simulation time budget. This dramatically
//     increases TX count in the scoreboard summary.
//     (Real DRAM is ~100ns; 8 cycles at 10ns/period = 80ns
//     which is still physically plausible for an SRAM-backed
//     demo model.)
// ============================================================

module dram_model #(
    parameter DATA_WIDTH  = 32,
    parameter ADDR_WIDTH  = 32,
    parameter DEPTH       = 1024,
    parameter LATENCY     = 8          // reduced from 100 → more TX completions
)(
    input  wire clk,
    input  wire rst,

    input  wire                  dram_req,
    input  wire                  dram_we,
    input  wire [ADDR_WIDTH-1:0] dram_addr,
    input  wire [DATA_WIDTH-1:0] dram_wdata,

    output reg  [DATA_WIDTH-1:0] dram_rdata,
    output reg                   dram_ready
);

    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    reg [6:0]            latency_cnt;
    reg                  pending;
    reg [ADDR_WIDTH-1:0] pending_addr;
    reg                  pending_we;
    reg [DATA_WIDTH-1:0] pending_wdata;

    integer i;

    always @(posedge clk) begin
        if (rst) begin
            // Each word = 0xCAFE_xxxx (word index in low 16 bits).
            // Unique per address, easy to read in UVM log.
            for (i = 0; i < DEPTH; i = i + 1)
                mem[i] <= 32'hCAFE_0000 | (i[15:0]);

            pending     <= 0;
            latency_cnt <= 0;
            dram_ready  <= 0;
            dram_rdata  <= 0;

        end else begin
            dram_ready <= 0;

            if (!pending && dram_req) begin
                pending       <= 1;
                pending_addr  <= dram_addr;
                pending_we    <= dram_we;
                pending_wdata <= dram_wdata;
                latency_cnt   <= 0;
            end

            else if (pending) begin
                latency_cnt <= latency_cnt + 1;

                if (latency_cnt == LATENCY - 1) begin
                    pending    <= 0;
                    dram_ready <= 1;

                    if (pending_we) begin
                        // Eviction write — store so next read returns
                        // the modified value (proves coherent writeback)
                        mem[pending_addr[11:2]] <= pending_wdata;
                        dram_rdata <= pending_wdata;
                    end else begin
                        dram_rdata <= mem[pending_addr[11:2]];
                    end
                end
            end
        end
    end

endmodule
`endif

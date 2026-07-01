`ifndef PHANTOM_CLASSIFIER_V
`define PHANTOM_CLASSIFIER_V

`timescale 1ns/1ps

module phantom_classifier #(
    parameter CACHE_DEPTH  = 256,
    parameter WRITE_HIGH   = 4'd10,
    parameter WRITE_LOW    = 4'd6,
    parameter SHARE_HIGH   = 4'd6,
    parameter SHARE_LOW    = 4'd2
)(
    input  wire clk,
    input  wire rst,

    input  wire        PrRd,
    input  wire        PrWr,
    input  wire        hit,
    input  wire [7:0]  index,

    input  wire        snoop_valid,
    input  wire        snoop_hit,
    input  wire [7:0]  snoop_index,

    // Single output: full per-line selection vector
    // sel[i] = 0 -> MOESI, sel[i] = 1 -> ACE
    output wire [CACHE_DEPTH-1:0] sel,

    output wire [3:0] dbg_write_cnt [0:3],
    output wire [3:0] dbg_share_cnt [0:3]
);

    reg [3:0] write_cnt [0:CACHE_DEPTH-1];
    reg [3:0] share_cnt [0:CACHE_DEPTH-1];
    reg       sel_r     [0:CACHE_DEPTH-1];

    integer i;

    always @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < CACHE_DEPTH; i = i + 1) begin
                write_cnt[i] <= 4'd0;
                share_cnt[i] <= 4'd0;
                sel_r[i]     <= 1'b0;
            end
        end else begin

            // Processor hit tracking
            if (hit) begin
                if (PrWr) begin
                    if (write_cnt[index] != 4'd15)
                        write_cnt[index] <= write_cnt[index] + 1;
                end else if (PrRd) begin
                    if (write_cnt[index] != 4'd0)
                        write_cnt[index] <= write_cnt[index] - 1;
                end
            end

            // Snoop hit tracking
            if (snoop_valid && snoop_hit) begin
                if (share_cnt[snoop_index] != 4'd15)
                    share_cnt[snoop_index] <= share_cnt[snoop_index] + 1;
            end

            // Decay share counters
            for (i = 0; i < CACHE_DEPTH; i = i + 1) begin
                if (!(snoop_valid && snoop_hit && snoop_index == i)) begin
                    if (share_cnt[i] != 4'd0)
                        share_cnt[i] <= share_cnt[i] - 1;
                end
            end

            // Classification with hysteresis — processor index
            if (hit) begin
                if (share_cnt[index] >= SHARE_HIGH)
                    sel_r[index] <= 1'b0; // MOESI: sharing detected
                else if (share_cnt[index] <= SHARE_LOW) begin
                    if (write_cnt[index] >= WRITE_HIGH)
                        sel_r[index] <= 1'b1; // ACE: write-heavy private
                    else if (write_cnt[index] <= WRITE_LOW)
                        sel_r[index] <= 1'b0; // MOESI: default
                end

                // Debug display when protocol switches
                if (sel_r[index] == 1'b0 && write_cnt[index] >= WRITE_HIGH
                    && share_cnt[index] <= SHARE_LOW)
                    $display("[PHANTOM] t=%0t line=%0d switching to ACE (wr=%0d sh=%0d)",
                        $time, index, write_cnt[index], share_cnt[index]);
            end

            // Classification — snoop index: force MOESI when shared
            if (snoop_valid && snoop_hit) begin
                sel_r[snoop_index] <= 1'b0;
                $display("[PHANTOM] t=%0t line=%0d MOESI forced (snoop hit, sh=%0d)",
                    $time, snoop_index, share_cnt[snoop_index]);
            end

        end
    end

    // Full vector output
    genvar g;
    generate
        for (g = 0; g < CACHE_DEPTH; g = g + 1) begin : SEL_OUT
            assign sel[g] = sel_r[g];
        end
    endgenerate

    assign dbg_write_cnt[0] = write_cnt[0];
    assign dbg_write_cnt[1] = write_cnt[1];
    assign dbg_write_cnt[2] = write_cnt[2];
    assign dbg_write_cnt[3] = write_cnt[3];

    assign dbg_share_cnt[0] = share_cnt[0];
    assign dbg_share_cnt[1] = share_cnt[1];
    assign dbg_share_cnt[2] = share_cnt[2];
    assign dbg_share_cnt[3] = share_cnt[3];

endmodule

`endif

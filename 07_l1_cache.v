`ifndef L1_CACHE_V
`define L1_CACHE_V

`timescale 1ns/1ps
`include "phantom_classifier.v"

module l1_cache #(
    parameter DATA_WIDTH  = 32,
    parameter ADDR_WIDTH  = 32,
    parameter CACHE_DEPTH = 256
)(
    input  wire clk,
    input  wire rst,

    input  wire mem_read,
    input  wire mem_write,
    input  wire [ADDR_WIDTH-1:0] addr,
    input  wire [DATA_WIDTH-1:0] write_data,

    output reg  [DATA_WIDTH-1:0] read_data,
    output reg  cache_ready,

    input  wire snoop_valid,
    input  wire snoop_invalidate,
    input  wire [ADDR_WIDTH-1:0] snoop_addr,

    input  wire [DATA_WIDTH-1:0] bus_data,
    input  wire bus_data_valid,
    input  wire shared,

    output wire busRd,
    output wire busRdX,
    output wire busUpgr,

    output wire supply_valid,
    output reg  [DATA_WIDTH-1:0] supply_data,
    output reg  [ADDR_WIDTH-1:0] supply_addr
);

    // ================= CACHE ARRAYS =================
    reg [DATA_WIDTH-1:0] cache_data  [0:CACHE_DEPTH-1];
    reg [ADDR_WIDTH-1:0] cache_tag   [0:CACHE_DEPTH-1];
    reg                  cache_valid [0:CACHE_DEPTH-1];
    reg [2:0]            cache_state [0:CACHE_DEPTH-1];

    integer i;

    // ================= ADDRESS DECODE =================
    wire [7:0]  index       = addr[9:2];
    wire [21:0] tag         = addr[31:10];

    wire [7:0]  snoop_index = snoop_addr[9:2];
    wire [21:0] snoop_tag   = snoop_addr[31:10];

    // ================= HIT DETECT =================
    wire hit = cache_valid[index] &&
               (cache_tag[index] == tag) &&
               (cache_state[index] != 3'd0);

    wire snoop_hit = cache_valid[snoop_index] &&
                     (cache_tag[snoop_index] == snoop_tag) &&
                     (cache_state[snoop_index] != 3'd0);

    // ================= MISS TRACKING =================
    reg [ADDR_WIDTH-1:0] miss_addr;
    reg                  miss_is_write;
    reg [DATA_WIDTH-1:0] miss_write_data;
    reg                  miss_pending;

    wire [7:0]  miss_index = miss_addr[9:2];
    wire [21:0] miss_tag   = miss_addr[31:10];

    // ================= CLASSIFIER =================
    // proto_sel[i]=0 -> MOESI, proto_sel[i]=1 -> ACE
    wire [CACHE_DEPTH-1:0] proto_sel;

    wire proc_use_ace  = proto_sel[index];
    wire snoop_use_ace = proto_sel[snoop_index];
    wire fill_use_ace  = miss_pending ? proto_sel[miss_index] : 1'b0;

    phantom_classifier classifier (
        .clk(clk),
        .rst(rst),
        .PrRd(mem_read),
        .PrWr(mem_write),
        .hit(hit),
        .index(index),
        .snoop_valid(snoop_valid),
        .snoop_hit(snoop_hit),
        .snoop_index(snoop_index),
        .sel(proto_sel),          // <<< FIXED: was sel_line(proto_sel) - wrong port/width
        .dbg_write_cnt(),
        .dbg_share_cnt()
    );

    // ================= PROCESSOR FSMs =================
    wire m_busRd, m_busRdX, m_busUpgr, m_supply, m_inval;
    wire [2:0] m_next;

    wire a_busRd, a_busRdX, a_busUpgr, a_supply, a_inval;
    wire [2:0] a_next;

    moesi_fsm m_proc_fsm (
        .clk(clk), .rst(rst),
        .curr_state(cache_state[index]),
        .PrRd(mem_read  & ~snoop_valid),
        .PrWr(mem_write & ~snoop_valid),
        .BusRd(1'b0), .BusRdX(1'b0), .BusUpgr(1'b0),
        .shared(shared),
        .BusRd_o(m_busRd), .BusRdX_o(m_busRdX), .BusUpgr_o(m_busUpgr),
        .supply_valid(m_supply), .invalidate(m_inval),
        .next_state(m_next)
    );

    ace_fsm a_proc_fsm (
        .curr_state(cache_state[index]),
        .PrRd(mem_read  & ~snoop_valid),
        .PrWr(mem_write & ~snoop_valid),
        .BusRd(1'b0), .BusRdX(1'b0), .BusUpd(1'b0),
        .shared(shared),
        .BusRd_o(a_busRd), .BusRdX_o(a_busRdX), .BusUpd_o(a_busUpgr),
        .supply_valid(a_supply), .invalidate(a_inval),
        .next_state(a_next)
    );

    wire busRd_w   = proc_use_ace ? a_busRd   : m_busRd;
    wire busRdX_w  = proc_use_ace ? a_busRdX  : m_busRdX;
    wire busUpgr_w = proc_use_ace ? a_busUpgr : m_busUpgr;
    wire [2:0] proc_next_w = proc_use_ace ? a_next : m_next;

    assign busRd   = busRd_w;
    assign busRdX  = busRdX_w;
    assign busUpgr = busUpgr_w;

    // ================= SNOOP FSMs =================
    wire sm_supply, sm_inval;
    wire [2:0] sm_next;
    wire sa_supply, sa_inval;
    wire [2:0] sa_next;

    moesi_fsm m_snoop_fsm (
        .clk(clk), .rst(rst),
        .curr_state(cache_state[snoop_index]),
        .PrRd(1'b0), .PrWr(1'b0),
        .BusRd (snoop_valid & snoop_hit & ~snoop_invalidate),
        .BusRdX(snoop_valid & snoop_hit &  snoop_invalidate),
        .BusUpgr(1'b0),
        .shared(shared),
        .BusRd_o(), .BusRdX_o(), .BusUpgr_o(),
        .supply_valid(sm_supply), .invalidate(sm_inval),
        .next_state(sm_next)
    );

    ace_fsm a_snoop_fsm (
        .curr_state(cache_state[snoop_index]),
        .PrRd(1'b0), .PrWr(1'b0),
        .BusRd (snoop_valid & snoop_hit & ~snoop_invalidate),
        .BusRdX(snoop_valid & snoop_hit &  snoop_invalidate),
        .BusUpd(1'b0),
        .shared(shared),
        .BusRd_o(), .BusRdX_o(), .BusUpd_o(),
        .supply_valid(sa_supply), .invalidate(sa_inval),
        .next_state(sa_next)
    );

    wire snoop_supply_w = snoop_use_ace ? sa_supply : sm_supply;
    wire snoop_inval_w  = snoop_use_ace ? sa_inval  : sm_inval;
    wire [2:0] snoop_next_w = snoop_use_ace ? sa_next : sm_next;

    assign supply_valid = snoop_supply_w;

    // ================= FILL FSMs =================
    wire fm_supply, fm_inval;
    wire [2:0] fm_next;
    wire fa_supply, fa_inval;
    wire [2:0] fa_next;

    moesi_fsm m_fill_fsm (
        .clk(clk), .rst(rst),
        .curr_state(cache_state[miss_index]),
        .PrRd(~miss_is_write), .PrWr(miss_is_write),
        .BusRd(1'b0), .BusRdX(1'b0), .BusUpgr(1'b0),
        .shared(shared),
        .BusRd_o(), .BusRdX_o(), .BusUpgr_o(),
        .supply_valid(fm_supply), .invalidate(fm_inval),
        .next_state(fm_next)
    );

    ace_fsm a_fill_fsm (
        .curr_state(cache_state[miss_index]),
        .PrRd(~miss_is_write), .PrWr(miss_is_write),
        .BusRd(1'b0), .BusRdX(1'b0), .BusUpd(1'b0),
        .shared(shared),
        .BusRd_o(), .BusRdX_o(), .BusUpd_o(),
        .supply_valid(fa_supply), .invalidate(fa_inval),
        .next_state(fa_next)
    );

    wire [2:0] fill_next_w = fill_use_ace ? fa_next : fm_next;

    // ================= SEQUENTIAL =================
    always @(posedge clk) begin
        if (rst) begin
            cache_ready     <= 1;
            miss_pending    <= 0;
            read_data       <= 0;
            supply_data     <= 0;
            supply_addr     <= 0;
            for (i = 0; i < CACHE_DEPTH; i = i + 1) begin
                cache_valid[i] <= 0;
                cache_state[i] <= 0;
                cache_tag[i]   <= 0;
                cache_data[i]  <= 0;
            end
        end else begin

            // SNOOP PATH (highest priority)
            if (snoop_valid && snoop_hit) begin
                if (snoop_inval_w) begin
                    cache_state[snoop_index] <= 3'd0;
                    cache_valid[snoop_index] <= 1'b0;
                end else begin
                    cache_state[snoop_index] <= snoop_next_w;
                end
                if (snoop_supply_w) begin
                    supply_data <= cache_data[snoop_index];
                    supply_addr <= snoop_addr;
                end
            end

            // FILL PATH
            if (bus_data_valid && miss_pending) begin
                cache_valid[miss_index] <= 1;
                cache_tag[miss_index]   <= miss_tag;
                cache_state[miss_index] <= fill_next_w;
                if (miss_is_write)
                    cache_data[miss_index] <= miss_write_data;
                else begin
                    cache_data[miss_index] <= bus_data;
                    read_data              <= bus_data;
                end
                miss_pending <= 0;
                cache_ready  <= 1;
            end

            // PROCESSOR PATH
            if (mem_read || mem_write) begin
                if (hit) begin
                    cache_state[index] <= proc_next_w;
                    cache_ready        <= 1;
                    if (mem_read)
                        read_data <= cache_data[index];
                    if (mem_write)
                        cache_data[index] <= write_data;
                end else if (!miss_pending) begin
                    cache_ready     <= 0;
                    miss_addr       <= addr;
                    miss_is_write   <= mem_write;
                    miss_write_data <= write_data;
                    miss_pending    <= 1;
                end
            end

        end
    end

endmodule
`endif

module l2_stub #(
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 32,
    parameter DEPTH      = 256,
    parameter LATENCY    = 4        // L2 hit latency (unchanged)
)(
    input  wire clk,
    input  wire rst,

    // === Bus request (from shared_bus) [23] ===
    input  wire                  busRd,
    input  wire                  busRdX,
    input  wire [ADDR_WIDTH-1:0] addr,

    // === Write-back from cache ===
    input  wire                  supply_valid,
    input  wire [DATA_WIDTH-1:0] supply_data,

    // === Output to bus ===
    output reg  [DATA_WIDTH-1:0] bus_data,
    output reg                   bus_data_valid,
    output reg                   ready,

    // === NEW: DRAM interface ===
    output reg                   dram_req,
    output reg                   dram_we,
    output reg  [ADDR_WIDTH-1:0] dram_addr,
    output reg  [DATA_WIDTH-1:0] dram_wdata,
    input  wire [DATA_WIDTH-1:0] dram_rdata,
    input  wire                  dram_ready
);

    // ===== L2 Storage =====
    reg [DATA_WIDTH-1:0] mem   [0:DEPTH-1];
    reg                  valid [0:DEPTH-1];   // NEW

    // ===== State Machine =====
    localparam IDLE       = 2'd0;
    localparam L2_WAIT    = 2'd1;   // waiting L2 hit latency
    localparam DRAM_WAIT  = 2'd2;   // waiting DRAM (L2 miss)

    reg [1:0]  state;
    reg [2:0]  latency_cnt;
    reg [ADDR_WIDTH-1:0] pending_addr;
    reg        pending_is_write;

    integer i;

    always @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < DEPTH; i = i + 1) begin
                valid[i] <= 1'b0;       // all invalid
                mem[i]   <= 32'b0;
            end
            state          <= IDLE;
            bus_data_valid <= 0;
            ready          <= 0;
            dram_req       <= 0;
            dram_we        <= 0;

        end else begin

            bus_data_valid <= 0;
            ready          <= 0;
            dram_req       <= 0;

            // === Handle write-back from cache [9] ===
            if (supply_valid) begin
                mem[addr[9:2]]   <= supply_data;   // fixed: was DEADBEEF
                valid[addr[9:2]] <= 1'b1;
            end

            case (state)

                // =========================================
                IDLE: begin
                    if (busRd || busRdX) begin
                        pending_addr     <= addr;
                        pending_is_write <= busRdX;
                        latency_cnt      <= 0;
                        state            <= L2_WAIT;
                    end
                end

                // =========================================
                L2_WAIT: begin
                    // Count L2 access latency (4 cycles) [9]
                    latency_cnt <= latency_cnt + 1;

                    if (latency_cnt == LATENCY - 1) begin

                        if (valid[pending_addr[9:2]]) begin
                            // ===== L2 HIT =====
                            bus_data       <= mem[pending_addr[9:2]];
                            bus_data_valid <= 1;
                            ready          <= 1;
                            state          <= IDLE;

                        end else begin
                            // ===== L2 MISS → go to DRAM =====
                            dram_req  <= 1;
                            dram_we   <= 0;
                            dram_addr <= pending_addr;
                            state     <= DRAM_WAIT;
                        end
                    end
                end

                // =========================================
                DRAM_WAIT: begin
                    // Wait for DRAM 100-cycle response
                    if (dram_ready) begin
                        // Fill L2 line
                        mem[pending_addr[9:2]]   <= dram_rdata;
                        valid[pending_addr[9:2]] <= 1'b1;

                        // Serve the original bus request
                        bus_data       <= dram_rdata;
                        bus_data_valid <= 1;
                        ready          <= 1;
                        state          <= IDLE;
                    end
                end

            endcase
        end
    end

endmodule
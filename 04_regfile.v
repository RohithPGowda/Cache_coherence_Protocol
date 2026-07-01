// ============================================================
// Module 4: Register File
// RISC-V Single-Cycle Core
// ============================================================
// 32 x 32-bit general purpose registers (x0 - x31)
// x0 is hardwired to zero — writes to x0 are ignored.
// Supports:
//   - 2 asynchronous reads (combinational)
//   - 1 synchronous write (on clock edge)
// ============================================================

module regfile (
    input  wire        clk,
    input  wire        reg_write,   // Write enable
    input  wire [4:0]  rs1,         // Read address 1
    input  wire [4:0]  rs2,         // Read address 2
    input  wire [4:0]  rd,          // Write address
    input  wire [31:0] write_data,  // Data to write
    output wire [31:0] read_data1,  // Data from rs1
    output wire [31:0] read_data2   // Data from rs2
);

    reg [31:0] regs [0:31];

    // Initialise all registers to 0
    integer i;
    initial begin
        for (i = 0; i < 32; i = i + 1)
            regs[i] = 32'b0;
    end

    // Synchronous write — x0 is never written (hardwired zero)
    always @(posedge clk) begin
        if (reg_write && rd != 5'b00000)
            regs[rd] <= write_data;
    end

    // Asynchronous reads — x0 always returns 0
    assign read_data1 = (rs1 == 5'b0) ? 32'b0 : regs[rs1];
    assign read_data2 = (rs2 == 5'b0) ? 32'b0 : regs[rs2];

endmodule

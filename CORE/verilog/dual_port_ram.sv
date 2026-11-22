//============================================================================
//
//  dual_port_ram for Vivado (MEGA65)
//
//  Drop-in replacement for the MiSTer Arcade-ArmedF rtl/mem/dual_port_ram.vhd,
//  which wraps Intel's altsyncram and cannot be synthesised by Vivado.
//
//  Same parameters and ports. Behaviour matches the altsyncram setup used
//  upstream: address registered on the clock edge when clken is high,
//  1 clock read latency, new data on read-during-write on the same port.
//  Uses the Xilinx true-dual-port write-first inference template.
//
//  All ports must be connected (terraf_core.sv connects every one of them).
//
//============================================================================

`default_nettype none

module dual_port_ram #(
    parameter LEN        = 8192,
    parameter DATA_WIDTH = 8
) (
    // port A
    input  wire                     clock_a,
    input  wire                     clken_a,
    input  wire [$clog2(LEN)-1:0]   address_a,
    input  wire                     wren_a,
    input  wire [DATA_WIDTH-1:0]    data_a,
    output reg  [DATA_WIDTH-1:0]    q_a,

    // port B
    input  wire                     clock_b,
    input  wire                     clken_b,
    input  wire [$clog2(LEN)-1:0]   address_b,
    input  wire                     wren_b,
    input  wire [DATA_WIDTH-1:0]    data_b,
    output reg  [DATA_WIDTH-1:0]    q_b
);

reg [DATA_WIDTH-1:0] mem [0:LEN-1];

always @(posedge clock_a) begin
    if (clken_a) begin
        if (wren_a) begin
            mem[address_a] <= data_a;
            q_a <= data_a;
        end else begin
            q_a <= mem[address_a];
        end
    end
end

always @(posedge clock_b) begin
    if (clken_b) begin
        if (wren_b) begin
            mem[address_b] <= data_b;
            q_b <= data_b;
        end else begin
            q_b <= mem[address_b];
        end
    end
end

endmodule

`default_nettype wire

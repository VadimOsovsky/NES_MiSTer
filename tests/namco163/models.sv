// Simulation substitutes for the VHDL register and synchronous dual-port RAM.
// Not included in the Quartus project.
module eReg_SavestateV #(parameter ADR=0, parameter [63:0] DEF=0)
(input clk, input [63:0] din, input [9:0] addr, input wr, rst,
 output [63:0] bus_out, input [63:0] value, output reg [63:0] saved=DEF);
assign bus_out = addr==ADR ? value : 0;
always @(posedge clk)
 if (rst) saved <= DEF;
 else if (wr && addr==ADR) saved <= din;
endmodule

module dpram #(parameter widthad_a=7)
(input clock_a, input [widthad_a-1:0] address_a, input wren_a,byteena_a,
 input [7:0] data_a, output reg [7:0] q_a,
 input clock_b, input [widthad_a-1:0] address_b, input wren_b,byteena_b,
 input [7:0] data_b, output reg [7:0] q_b);
reg [7:0] mem[0:(1<<widthad_a)-1];
initial for(integer j=0;j<(1<<widthad_a);j=j+1) mem[j]=0;
always @(posedge clock_a) begin
 q_a<=mem[address_a];
 if(wren_a && byteena_a) mem[address_a]<=data_a;
end
always @(posedge clock_b) begin
 q_b<=mem[address_b];
 if(wren_b && byteena_b) mem[address_b]<=data_b;
end
endmodule
import regs_savestates::*;

// Namco mappers

module N163(
	input        clk,         // System clock
	input        ce,          // M2 ~cpu_clk
	input        enable,      // Mapper enabled
	input [63:0] flags,       // Cart flags
	input [15:0] prg_ain,     // prg address
	inout [21:0] prg_aout_b,  // prg address out
	input        prg_read,    // prg read
	input        prg_write,   // prg write
	input  [7:0] prg_din,     // prg data in
	inout  [7:0] prg_dout_b,  // prg data out
	inout        prg_allow_b, // Enable access to memory for the specified operation.
	input [13:0] chr_ain,     // chr address in
	inout [21:0] chr_aout_b,  // chr address out
	input        chr_read,    // chr ram read
	inout        chr_allow_b, // chr allow write
	inout        vram_a10_b,  // Value for A10 address line
	inout        vram_ce_b,   // True if the address should be routed to the internal 2kB VRAM.
	inout        irq_b,       // IRQ
	input [15:0] audio_in,    // Inverted audio from APU
	inout [15:0] audio_b,     // Mixed audio output
	inout [15:0] flags_out_b, // flags {0, 0, 0, 0, has_savestate, prg_conflict, prg_bus_write, has_chr_dout}
	// Special ports
	input [7:0] audio_dout,
	// savestates              
	input       [63:0]  SaveStateBus_Din,
	input       [ 9:0]  SaveStateBus_Adr,
	input               SaveStateBus_wren,
	input               SaveStateBus_rst,
	input               SaveStateBus_load,
	output      [63:0]  SaveStateBus_Dout
);

assign prg_aout_b   = enable ? prg_aout : 22'hZ;
assign prg_dout_b   = enable ? prg_dout : 8'hZ;
assign prg_allow_b  = enable ? prg_allow : 1'hZ;
assign chr_aout_b   = enable ? chr_aout : 22'hZ;
assign chr_allow_b  = enable ? chr_allow : 1'hZ;
assign vram_a10_b   = enable ? vram_a10 : 1'hZ;
assign vram_ce_b    = enable ? vram_ce : 1'hZ;
assign irq_b        = enable ? irq : 1'hZ;
assign flags_out_b  = enable ? flags_out : 16'hZ;
assign audio_b      = enable ? audio[15:0] : 16'hZ;

wire [21:0] prg_aout, chr_aout;
wire prg_allow;
wire chr_allow;
wire vram_a10;
wire vram_ce;
wire irq;
wire [15:0] flags_out = {12'h0, 1'b1, 1'b0, prg_bus_write, 1'b0};
wire prg_bus_write = nesprg_oe;
wire [7:0] prg_dout;
wire [15:0] audio = audio_in;

wire nesprg_oe;
wire [7:0] neschrdout;
wire neschr_oe;
wire wram_oe;
wire wram_we;
wire prgram_we;
wire chrram_oe;
wire prgram_oe;
wire [18:13] ramprgaout;
wire exp6;
reg [7:0] m2;
wire m2_n = 1;//~ce;  //m2_n not used as clk.  Invert m2 (ce).
wire [18:10] chr_aoutm;

wire [3:0] prg_ram_size = flags[29:26];
wire [3:0] prg_nvram_size = flags[34:31];
wire is_nes20 = flags[35];
// Default to having PRG RAM if no NES2.0 header
wire has_prg_ram = |{~is_nes20, prg_ram_size, prg_nvram_size};
// 2KB PRG RAM for mapper 210
wire ram_2k = (prg_ram_size == 4'h5 || prg_nvram_size == 4'h5);

always @(posedge clk) begin
	if (SaveStateBus_load) begin
		m2 <= 8'd0;
	end else begin
		m2[7:1] <= m2[6:0];
		m2[0] <= ce;
	end
end

MAPN163 n163
(
	m2[7], m2_n, clk, ~enable, prg_write, nesprg_oe, 0,
	1, prg_ain, chr_ain, prg_din, 8'b0, prg_dout,
	neschrdout, neschr_oe, chr_allow, chrram_oe, wram_oe, wram_we, prgram_we,
	prgram_oe, chr_aoutm, ramprgaout, irq, vram_ce, exp6,
	0, 7'b1111111, 6'b111111, flags[14], flags[16], flags[15],
	ce, (flags[7:0]==210), flags[24:21], audio_dout,
	// savestates
	SaveStateBus_Din, 
	SaveStateBus_Adr,
	SaveStateBus_wren,
	SaveStateBus_rst,
	SaveStateBus_load,
	SaveStateBus_Dout
);

assign chr_aout[21:18] = {4'b1000};
assign chr_aout[17:10] = chr_aoutm[17:10];
assign chr_aout[9:0] = chr_ain[9:0];
assign vram_a10 = chr_aout[10];

wire [21:13] prg_aout_tmp = {3'b00_0, ramprgaout};
wire [21:13] prg_ram = {9'b11_1100_000};
wire prg_is_ram = (prg_ain[15:13] == 3'b011) & has_prg_ram;

assign prg_aout[21:13] = prg_is_ram ? prg_ram : prg_aout_tmp;
assign prg_aout[12:11] = (prg_is_ram & ram_2k) ? 2'b00 : prg_ain[12:11];
assign prg_aout[10:0] = prg_ain[10:0];
assign prg_allow = (prg_ain[15] && !prg_write) || prg_is_ram;

endmodule


//Taken from Loopy's Power Pak mapper source mapN106.v
//fixme- sound ram is supposed to be readable (does this affect any games?)
module MAPN163(     //signal descriptions in powerpak.v
	input m2,
	input m2_n,
	input clk20,

	input reset,
	input nesprg_we,
	output nesprg_oe,
	input neschr_rd,
	input neschr_wr,
	input [15:0] prgain,
	input [13:0] chrain,
	input [7:0] nesprgdin,
	input [7:0] ramprgdin,
	output reg [7:0] nesprgdout,

	output [7:0] neschrdout,
	output neschr_oe,

	output reg chrram_we,
	output reg chrram_oe,
	output wram_oe,
	output wram_we,
	output prgram_we,
	output prgram_oe,
	output reg [18:10] ramchraout,
	output [18:13] ramprgaout,
	output irq,
	output reg ciram_ce,
	output exp6,

	input cfg_boot,
	input [18:12] cfg_chrmask,
	input [18:13] cfg_prgmask,
	input cfg_vertical,
	input cfg_fourscreen,
	input cfg_chrram,

	input ce,// add
	input mapper210,
	input [3:0] submapper,
	//output [15:0] snd_level,
	input [7:0] audio_dout,
	// savestates              
	input       [63:0]  SaveStateBus_Din,
	input       [ 9:0]  SaveStateBus_Adr,
	input               SaveStateBus_wren,
	input               SaveStateBus_rst,
	input               SaveStateBus_load,
	output      [63:0]  SaveStateBus_Dout
);

localparam SAVESTATE_MODULES    = 3;
wire [63:0] SaveStateBus_wired_or[0:SAVESTATE_MODULES-1];
wire [63:0] SS_MAP1, SS_MAP2, SS_MAP3;
wire [63:0] SS_MAP1_BACK, SS_MAP2_BACK, SS_MAP3_BACK;

assign exp6 = 0;

reg [1:0] chr_en;
reg [5:0] prg89,prgAB,prgCD;
reg [7:0] chr0,chr1,chr2,chr3,chr4,chr5,chr6,chr7,chr10,chr11,chr12,chr13;
reg [1:0] mirror;
wire submapper1 = (submapper == 1);

always@(posedge clk20) begin
	if (reset) begin
		mirror <= cfg_vertical ? 2'b01 : 2'b10;
	end else if (SaveStateBus_load) begin
		chr0   <= SS_MAP1[ 7: 0];
		chr1   <= SS_MAP1[15: 8];
		chr2   <= SS_MAP1[23:16];
		chr3   <= SS_MAP1[31:24];
		chr4   <= SS_MAP1[39:32];
		chr5   <= SS_MAP1[47:40];
		chr6   <= SS_MAP1[55:48];
		chr7   <= SS_MAP1[63:56];
		chr10  <= SS_MAP2[23:16];
		chr11  <= SS_MAP2[31:24];
		chr12  <= SS_MAP2[39:32];
		chr13  <= SS_MAP2[47:40];
		chr_en <= SS_MAP2[49:48];
		prg89  <= SS_MAP2[55:50];
		prgAB  <= SS_MAP2[61:56];
		prgCD  <= SS_MAP3[ 5: 0];
		mirror <= SS_MAP3[ 7: 6];
	end else if(ce && nesprg_we)
		case(prgain[15:11])
			5'b10000: chr0<=nesprgdin;              //8000
			5'b10001: chr1<=nesprgdin;
			5'b10010: chr2<=nesprgdin;              //9000
			5'b10011: chr3<=nesprgdin;
			5'b10100: chr4<=nesprgdin;              //A000
			5'b10101: chr5<=nesprgdin;
			5'b10110: chr6<=nesprgdin;              //B000
			5'b10111: chr7<=nesprgdin;
			5'b11000: chr10<=nesprgdin;             //C000
			5'b11001: chr11<=nesprgdin;
			5'b11010: chr12<=nesprgdin;             //D000
			5'b11011: chr13<=nesprgdin;
			5'b11100: {mirror,prg89}<=nesprgdin;    //E000
			5'b11101: {chr_en,prgAB}<=nesprgdin;    //E800
			5'b11110: prgCD<=nesprgdin[5:0];        //F000
			//5'b11111:                             //F800 (sound)
		endcase
end

//IRQ
reg [15:0] count;
wire [15:0] count_next=count+1'd1;
wire countup=count[15] & ~&count[14:0];
reg timeout;
assign irq = timeout & ~mapper210;
always@(posedge clk20) begin
if (SaveStateBus_load) begin
	count   <= SS_MAP3[23: 8];
	timeout <= SS_MAP3[   24];
end else if (ce) begin
	if(prgain[15:12]==4'b0101)
		timeout<=0;
	else if(count==16'hFFFF)
		timeout<=1;

	if(nesprg_we & prgain[15:11]==5'b01010)
		count[7:0]<=nesprgdin;
	else if(countup)
		count[7:0]<=count_next[7:0];

	if(nesprg_we & prgain[15:11]==5'b01011)
		count[15:8]<=nesprgdin;
	else if(countup)
		count[15:8]<=count_next[15:8];
	end
end

assign SS_MAP1_BACK[ 7: 0] = chr0;
assign SS_MAP1_BACK[15: 8] = chr1;
assign SS_MAP1_BACK[23:16] = chr2;
assign SS_MAP1_BACK[31:24] = chr3;
assign SS_MAP1_BACK[39:32] = chr4;
assign SS_MAP1_BACK[47:40] = chr5;
assign SS_MAP1_BACK[55:48] = chr6;
assign SS_MAP1_BACK[63:56] = chr7;

assign SS_MAP2_BACK[15: 0] = 16'b0; // free to be used
assign SS_MAP2_BACK[23:16] = chr10;
assign SS_MAP2_BACK[31:24] = chr11;
assign SS_MAP2_BACK[39:32] = chr12;
assign SS_MAP2_BACK[47:40] = chr13;
assign SS_MAP2_BACK[49:48] = chr_en;
assign SS_MAP2_BACK[55:50] = prg89;
assign SS_MAP2_BACK[61:56] = prgAB;
assign SS_MAP2_BACK[63:62] = 2'b0; // free to be used

assign SS_MAP3_BACK[ 5: 0] = prgCD;
assign SS_MAP3_BACK[ 7: 6] = mirror;
assign SS_MAP3_BACK[23: 8] = count;
assign SS_MAP3_BACK[   24] = timeout;
assign SS_MAP3_BACK[63:25] = 39'b0; // free to be used

//PRG bank
reg [18:13] prgbankin;
always@* begin
	case(prgain[14:13])
		0:prgbankin=prg89;
		1:prgbankin=prgAB;
		2:prgbankin=prgCD;
		3:prgbankin=6'b111111;
	endcase
end

assign ramprgaout[18:13]=prgbankin[18:13] & cfg_prgmask & {4'b1111,{2{prgain[15]}}};

//CHR control
reg chrram;
reg [17:10] chrbank;
always@* begin
	case(chrain[13:10])
		0:chrbank=chr0;
		1:chrbank=chr1;
		2:chrbank=chr2;
		3:chrbank=chr3;
		4:chrbank=chr4;
		5:chrbank=chr5;
		6:chrbank=chr6;
		7:chrbank=chr7;
		8,12:chrbank=chr10;
		9,13:chrbank=chr11;
		10,14:chrbank=chr12;
		11,15:chrbank=chr13;
	endcase

	chrram=(~(chrain[12]?chr_en[1]:chr_en[0]))&(&chrbank[17:15]);   //ram/rom select

	if(!chrain[13]) begin
		ciram_ce=chrram && ~mapper210;
		chrram_oe=neschr_rd;
		ramchraout[10]=chrbank[10];
	end else begin
		ciram_ce=(&chrbank[17:15]) | mapper210;
		chrram_oe=~ciram_ce & neschr_rd;
		casez({mapper210,submapper1,mirror,cfg_vertical})
			5'b0?_??_?: ramchraout[10] = chrbank[10];
			//5'b0?_?1_?: ramchraout[10] = chrain[10];
			5'b10_00_?: ramchraout[10] = 1'b0;
			5'b10_01_?: ramchraout[10] = chrain[10];
			5'b10_10_?: ramchraout[10] = chrain[11];
			5'b10_11_?: ramchraout[10] = 1'b1;
			5'b11_??_0: ramchraout[10] = chrain[11];
			5'b11_??_1: ramchraout[10] = chrain[10];
		endcase
	end
	// CIRAM writes use vram_ce. Only cartridge RAM accepts external writes.
	chrram_we=neschr_wr & ~ciram_ce & cfg_chrram;
	ramchraout[11]=chrbank[11];
	ramchraout[17:12]=chrbank[17:12] & cfg_chrmask[17:12];
	ramchraout[18]=ciram_ce;
end

assign wram_oe=m2_n & ~nesprg_we & prgain[15:13]==3'b011;
assign wram_we=m2_n &  nesprg_we & prgain[15:13]==3'b011;

assign prgram_we=0;
assign prgram_oe= ~cfg_boot & m2_n & ~nesprg_we & prgain[15];

wire config_rd = 0;
//wire [7:0] gg_out;
//gamegenie gg(m2, reset, nesprg_we, prgain, nesprgdin, ramprgdin, gg_out, config_rd);

//PRG data out
// No readable registers on mapper 210
wire mapper_oe = ~mapper210 & m2_n & ~nesprg_we & ((prgain[15:12]=='b0101) || (prgain[15:11]=='b01001));
always @* begin
	case(prgain[15:11])
		5'b01001: nesprgdout=audio_dout;
		5'b01010: nesprgdout=count[7:0];
		5'b01011: nesprgdout=count[15:8];
		default: nesprgdout=nesprgdin;
	endcase
end

assign nesprg_oe=wram_oe | prgram_oe | mapper_oe | config_rd;

assign neschr_oe=0;
assign neschrdout=0;

// savestate
wire [63:0] SaveStateBus_Dout_active = SaveStateBus_wired_or[0] | SaveStateBus_wired_or[1] | SaveStateBus_wired_or[2];
	
eReg_SavestateV #(SSREG_INDEX_MAP1, 64'h0000000000000000) iREG_SAVESTATE_MAP1 (clk20, SaveStateBus_Din, SaveStateBus_Adr, SaveStateBus_wren, SaveStateBus_rst, SaveStateBus_wired_or[0], SS_MAP1_BACK, SS_MAP1);  
eReg_SavestateV #(SSREG_INDEX_MAP2, 64'h0000000000000000) iREG_SAVESTATE_MAP2 (clk20, SaveStateBus_Din, SaveStateBus_Adr, SaveStateBus_wren, SaveStateBus_rst, SaveStateBus_wired_or[1], SS_MAP2_BACK, SS_MAP2);  
eReg_SavestateV #(SSREG_INDEX_MAP3, 64'h0000000000000000) iREG_SAVESTATE_MAP3 (clk20, SaveStateBus_Din, SaveStateBus_Adr, SaveStateBus_wren, SaveStateBus_rst, SaveStateBus_wired_or[2], SS_MAP3_BACK, SS_MAP3);  

assign SaveStateBus_Dout = ~reset ? SaveStateBus_Dout_active : 64'h0000000000000000;

endmodule

module namco163_mixed (
	input         clk,
	input         ce,
	input   [3:0] submapper,
	input         enable,
	input         wren,
	input  [15:0] addr_in,
	input   [7:0] data_in,
	output  [7:0] data_out,
	input  [15:0] audio_in,
	output [15:0] audio_out,
	// savestates              
	input       [63:0]  SaveStateBus_Din,
	input       [ 9:0]  SaveStateBus_Adr,
	input               SaveStateBus_wren,
	input               SaveStateBus_rst,
	input               SaveStateBus_load,
	output      [63:0]  SaveStateBus_Dout,
	
	input         Savestate_MAPRAMactive,    
	input  [6:0]  Savestate_MAPRAMAddr,     
	input         Savestate_MAPRAMRdEn,    
	input         Savestate_MAPRAMWrEn,    
	input  [7:0]  Savestate_MAPRAMWriteData,
	output [7:0]  Savestate_MAPRAMReadData
);

localparam SAVESTATE_MODULES    = 2;
wire [63:0] SaveStateBus_wired_or[0:SAVESTATE_MODULES-1];
wire [63:0] SS_MAP1;
wire [63:0] SS_MAP1_BACK;

reg disabled;

always@(posedge clk) begin
if (!enable) begin
	disabled <= 1'b0;
end else if (SaveStateBus_load) begin
	disabled <= SS_MAP1[0];
end else if (ce) begin
	if(wren & addr_in[15:11]==5'b11100)           //E000..E7FF
		disabled<=data_in[6];
	end
end

assign SS_MAP1_BACK[0]    = disabled;
assign SS_MAP1_BACK[63:1] = 63'b0; // free to be used

//sound
wire [15:0] n163_out;
// On boards without expansion sound the 128 bytes can hold save data.
wire no_sound = submapper == 1 || submapper == 2;

namco163_sound n163
(
	clk, ce, enable, disabled || no_sound, wren, addr_in, data_in, data_out, n163_out,
	// savestates
	SaveStateBus_Din, 
	SaveStateBus_Adr,
	SaveStateBus_wren,
	SaveStateBus_rst,
	SaveStateBus_load,
	SaveStateBus_wired_or[1],
	Savestate_MAPRAMactive,
	Savestate_MAPRAMAddr,     
	Savestate_MAPRAMRdEn,    
	Savestate_MAPRAMWrEn,    
	Savestate_MAPRAMWriteData,
	Savestate_MAPRAMReadData
);

// Both signals are inverted unsigned samples. Keep mixer headroom.
wire [15:0] apu = submapper == 5 ? (audio_in >> 2) :
                  submapper == 4 ? (audio_in >> 1) : audio_in;
wire [16:0] audio_mix = {1'b0, apu} + {1'b0, n163_out};
assign audio_out = (!enable || disabled || no_sound) ? audio_in : audio_mix[16:1];
// savestates
wire [63:0] SaveStateBus_Dout_active = SaveStateBus_wired_or[0] | SaveStateBus_wired_or[1];
	
eReg_SavestateV #(SSREG_INDEX_SNDMAP5, 64'h0000000000000000) iREG_SAVESTATE_MAP1 (clk, SaveStateBus_Din, SaveStateBus_Adr, SaveStateBus_wren, SaveStateBus_rst, SaveStateBus_wired_or[0], SS_MAP1_BACK, SS_MAP1);  

assign SaveStateBus_Dout = enable ? SaveStateBus_Dout_active : 64'h0000000000000000;

endmodule

module namco163_sound(
	input clk20,
	input m2,
	input enable,
	input disabled,
	input wr,
	input [15:0] ain,
	input [7:0] din,
	output reg [7:0] dout,
	output reg [15:0] out,
	// savestates              
	input       [63:0]  SaveStateBus_Din,
	input       [ 9:0]  SaveStateBus_Adr,
	input               SaveStateBus_wren,
	input               SaveStateBus_rst,
	input               SaveStateBus_load,
	output      [63:0]  SaveStateBus_Dout,
	
	input         Savestate_MAPRAMactive,    
	input  [6:0]  Savestate_MAPRAMAddr,     
	input         Savestate_MAPRAMRdEn,    
	input         Savestate_MAPRAMWrEn,    
	input  [7:0]  Savestate_MAPRAMWriteData,
	output reg [7:0] Savestate_MAPRAMReadData
);

localparam SAVESTATE_MODULES = 4;
wire [63:0] SS_MAP1, SS_MAP2, SS_MAP3, SS_MAP4;
wire [63:0] SS_MAP1_BACK, SS_MAP2_BACK, SS_MAP3_BACK, SS_MAP4_BACK;

reg autoinc;
reg [6:0] ram_ain;
wire [7:0] ram_dout;
wire [7:0] cpu_data;
wire cpu_port = ain[15:11] == 5'b01001;
wire cpu_write = m2 && wr && cpu_port && !Savestate_MAPRAMactive;

// cart_ce precedes cpu_ce by two master clocks. Hold the addressed byte
// through the CPU read even when the port address auto-increments.
always @(posedge clk20)
	if (m2 && cpu_port && !wr) dout <= cpu_data;

always @(posedge clk20) begin
	if (SaveStateBus_load)
		{autoinc,ram_ain} <= SS_MAP1[8:1];
	else if (m2) begin
		if (wr && ain[15:11] == 5'b11111)
			{autoinc,ram_ain} <= din;
		else if (cpu_port && autoinc)
			ram_ain <= ram_ain + 1'd1;
	end
end

// The N163 services one voice every 15 CPU cycles, starting with voice 7.
// Use the actual phase bytes in shared sound RAM. CPU phase writes and
// save states then see the same 24-bit accumulator as the oscillator.
reg [3:0] tick;
reg [2:0] ch, last;
reg [17:0] frequency;
reg [23:0] phase;
reg [2:0] phase_dirty;
reg [8:0] length;
reg phase_carry;
reg [7:0] index;
reg [3:0] sample;
reg signed [10:0] acc;
reg [6:0] addr;
reg [7:0] data;
reg write_phase;

// A shorter waveform can leave the old position several periods out of
// range. Reduce modulo length during the three phase writeback cycles.
function automatic [8:0] reduce(input [8:0] x, input [14:0] period);
	reduce = x >= period ? x - period : x;
endfunction
wire [16:0] fraction = {1'b0,phase[15:0]} + {1'b0,frequency[15:0]};
wire [8:0] position = {1'b0,ram_dout} + frequency[17:16] + fraction[16];
wire [8:0] partial_pos = {phase_carry,phase[23:16]};
wire [8:0] step6 = reduce(position, {length,6'b0});
wire [8:0] step7 = reduce(reduce(partial_pos, {length,5'b0}), {length,4'b0});
wire [8:0] step8 = reduce(reduce(partial_pos, {length,3'b0}), {length,2'b0});
wire [8:0] wrapped = reduce(reduce(partial_pos, {length,1'b0}), length);

always @* begin
	addr = {1'b1,ch,3'd0};
	data = 0;
	write_phase = 0;
	case (tick)
		0: addr = 7'h7f;
		1: addr = {1'b1,ch,3'd0};
		2: addr = {1'b1,ch,3'd1};
		3: addr = {1'b1,ch,3'd2};
		4: addr = {1'b1,ch,3'd3};
		5: addr = {1'b1,ch,3'd4};
		6: addr = {1'b1,ch,3'd5};
		7: begin addr = {1'b1,ch,3'd1}; data = phase[7:0];   write_phase = 1; end
		8: begin addr = {1'b1,ch,3'd3}; data = phase[15:8];  write_phase = 1; end
		9: begin addr = {1'b1,ch,3'd5}; data = wrapped[7:0]; write_phase = 1; end
		10: addr = {1'b1,ch,3'd6};
		11: addr = index[7:1];
		12: addr = {1'b1,ch,3'd7};
		default: addr = 0;
	endcase
end

wire signed [4:0] centered = $signed({1'b0,sample}) - 5'sd8;
wire signed [8:0] voice = centered * $signed({1'b0,ram_dout[3:0]});

// Normalize the sum by the number of enabled voices. Scale one DAC step
// to approximately 20/5000 of the APU range, without a hardware divider.
reg signed [9:0] gain;
always @* begin
	case (last)
		7: gain = 256;
		6: gain = 128;
		5: gain = 85;
		4: gain = 64;
		3: gain = 51;
		2: gain = 43;
		1: gain = 37;
		0: gain = 32;
	endcase
end
wire signed [20:0] scaled = acc * gain;
always @(posedge clk20) begin
	if (SaveStateBus_load) begin
		tick      <= SS_MAP1[12:9];
		ch        <= SS_MAP1[15:13];
		last      <= SS_MAP1[18:16];
		acc       <= SS_MAP1[29:19];
		out       <= SS_MAP1[45:30];
		index     <= SS_MAP1[53:46];
		sample    <= SS_MAP1[57:54];
		phase_dirty <= SS_MAP1[60:58];
		frequency <= SS_MAP2[17:0];
		phase     <= SS_MAP2[41:18];
		length    <= SS_MAP2[50:42];
		phase_carry <= SS_MAP2[51];
	end else if (!enable || disabled) begin
		tick <= 0;
		ch <= 7;
		last <= 7;
		acc <= 0;
		out <= 16'h8000;
		phase_dirty <= 0;
	end else if (m2 && !Savestate_MAPRAMactive) begin
		tick <= tick == 14 ? 0 : tick + 1'd1;
		// A CPU phase reset after a byte was fetched must survive writeback.
		if (tick == 0) phase_dirty <= 0;
		else if (cpu_write && ram_ain[6:3] == {1'b1,ch}) begin
			case (ram_ain[2:0])
				1: if (tick >= 2) phase_dirty[0] <= 1;
				3: if (tick >= 4) phase_dirty[1] <= 1;
				5: if (tick >= 6) phase_dirty[2] <= 1;
			endcase
		end
		case (tick)
			0: if (ch == 7) begin
				last <= ~ram_dout[6:4];
				acc <= 0;
			end
			1: frequency[7:0] <= ram_dout;
			2: phase[7:0] <= ram_dout;
			3: frequency[15:8] <= ram_dout;
			4: phase[15:8] <= ram_dout;
			5: begin
				frequency[17:16] <= ram_dout[1:0];
				length <= 9'd256 - {ram_dout[7:2],2'b00};
			end
			6: {phase_carry,phase} <= {step6,fraction[15:0]};
			7: {phase_carry,phase[23:16]} <= step7;
			8: {phase_carry,phase[23:16]} <= step8;
			9: {phase_carry,phase[23:16]} <= wrapped;
			10: index <= phase[23:16] + ram_dout;
			11: sample <= index[0] ? ram_dout[7:4] : ram_dout[3:0];
			12: acc <= acc + voice;
			14: begin
				if (ch == last) out <= 16'h8000 - scaled[15:0];
				ch <= ch == last ? 3'd7 : ch - 1'd1;
			end
		endcase
	end
end

wire phase_we = enable && !disabled && m2 && write_phase &&
                !phase_dirty[addr[2:1]] && !(cpu_write && ram_ain == addr);
dpram #(.widthad_a(7)) modtable
(
	.clock_a   (clk20),
	.address_a (ram_ain),
	.wren_a    (cpu_write),
	.byteena_a (1'b1),
	.data_a    (din),
	.q_a       (cpu_data),
	.clock_b   (clk20),
	.address_b (Savestate_MAPRAMactive ? Savestate_MAPRAMAddr : addr),
	.wren_b    (Savestate_MAPRAMactive ? Savestate_MAPRAMWrEn : phase_we),
	.byteena_b (1'b1),
	.data_b    (Savestate_MAPRAMactive ? Savestate_MAPRAMWriteData : data),
	.q_b       (ram_dout)
);

always @(posedge clk20) begin
	if (!enable) Savestate_MAPRAMReadData <= 0;
	else if (Savestate_MAPRAMRdEn) Savestate_MAPRAMReadData <= ram_dout;
end

assign SS_MAP1_BACK = {3'd0,phase_dirty,sample,index,out,acc,last,ch,tick,autoinc,ram_ain,1'b0};
assign SS_MAP2_BACK = {12'd0,phase_carry,length,phase,frequency};
assign SS_MAP3_BACK = 64'd0;
assign SS_MAP4_BACK = 64'd0;
wire [63:0] SaveStateBus_wired_or[0:SAVESTATE_MODULES-1];

wire [63:0] SaveStateBus_Dout_active = SaveStateBus_wired_or[0] | SaveStateBus_wired_or[1] | SaveStateBus_wired_or[2] | SaveStateBus_wired_or[3];
	
eReg_SavestateV #(SSREG_INDEX_SNDMAP1, 64'h000020000007e000) iREG_SAVESTATE_MAP1 (clk20, SaveStateBus_Din, SaveStateBus_Adr, SaveStateBus_wren, SaveStateBus_rst, SaveStateBus_wired_or[0], SS_MAP1_BACK, SS_MAP1);
eReg_SavestateV #(SSREG_INDEX_SNDMAP2, 64'h0000000000000000) iREG_SAVESTATE_MAP2 (clk20, SaveStateBus_Din, SaveStateBus_Adr, SaveStateBus_wren, SaveStateBus_rst, SaveStateBus_wired_or[1], SS_MAP2_BACK, SS_MAP2);  
eReg_SavestateV #(SSREG_INDEX_SNDMAP3, 64'h0000000000000000) iREG_SAVESTATE_MAP3 (clk20, SaveStateBus_Din, SaveStateBus_Adr, SaveStateBus_wren, SaveStateBus_rst, SaveStateBus_wired_or[2], SS_MAP3_BACK, SS_MAP3);  
eReg_SavestateV #(SSREG_INDEX_SNDMAP4, 64'h0000000000000000) iREG_SAVESTATE_MAP4 (clk20, SaveStateBus_Din, SaveStateBus_Adr, SaveStateBus_wren, SaveStateBus_rst, SaveStateBus_wired_or[3], SS_MAP4_BACK, SS_MAP4);  

assign SaveStateBus_Dout = enable ? SaveStateBus_Dout_active : 64'h0000000000000000;

endmodule

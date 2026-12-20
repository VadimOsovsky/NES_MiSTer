module bench;
reg clk=0, ce=0, wr=0, enable=0, ram=1, load=0;
reg [15:0] addr=0;
reg [7:0] din=0;
reg [13:0] ppu=0;
reg [3:0] sub=0;
reg [9:0] ssaddr=0;
reg [63:0] ssin=0;
reg sswrite=0, ssactive=0, ssramwrite=0;
reg [6:0] ssramaddr=0;
reg [7:0] ssramdata=0;
wire [63:0] ssout;
wire [7:0] ssramout;
wire we,ciram;
wire [18:10] ca;
wire [15:0] mixed;
wire [7:0] dout;
always #5 clk=~clk;

MAPN163 mapper(.clk20(clk),.m2(ce),.m2_n(1'b1),.ce(ce),.reset(1'b0),
 .prgain(addr),.nesprgdin(din),.nesprg_we(wr),.chrain(ppu),.neschr_wr(1'b1),
 .cfg_chrram(ram),.cfg_chrmask(7'h7f),.mapper210(1'b0),.submapper(sub),
 .chrram_we(we),.ramchraout(ca),.ciram_ce(ciram),.SaveStateBus_load(load));

namco163_mixed mix(.clk(clk),.ce(ce),.enable(enable),.wren(wr),.submapper(sub),
 .addr_in(addr),.data_in(din),.data_out(dout),.audio_in(16'h8000),.audio_out(mixed),
 .Savestate_MAPRAMactive(ssactive),.SaveStateBus_load(load),
 .SaveStateBus_Din(ssin),.SaveStateBus_Adr(ssaddr),.SaveStateBus_wren(sswrite),
 .SaveStateBus_rst(1'b0),.SaveStateBus_Dout(ssout),
 .Savestate_MAPRAMAddr(ssramaddr),.Savestate_MAPRAMRdEn(!ssramwrite),
 .Savestate_MAPRAMWrEn(ssramwrite),.Savestate_MAPRAMWriteData(ssramdata),
 .Savestate_MAPRAMReadData(ssramout));

task cpu(input [15:0] a,input [7:0] v,input w);
 begin
  @(negedge clk);addr=a;din=v;wr=w;
  repeat(10) @(negedge clk);
  ce=1; @(negedge clk); ce=0;wr=0;addr=0;
 end
endtask
task polyphony(input integer count);
 integer j,expected;
 begin
  enable=0;idle(1);
  sound(0,8'h1f);
  put('hf800,8'hc0);
  for(j=0;j<8;j=j+1)begin
   repeat(6) put('h4800,0);
   put('h4800,0);
   put('h4800,3 | (j==7 ? (count-1)<<4 : 0));
  end
  enable=1;idle(15*count);
  expected=(65536-7*3*count*((256+count/2)/count))/2;
  if(mixed!==expected[15:0])$fatal(1,"voices %d level %d expected %d",count,mixed,expected);
  if(count==2)begin
   sound('h76,1);idle(28);
   if(mixed!==16'h8000)$fatal(1,"opposite signals did not cancel");
  end
  $display("PASS voices=%0d",count);
 end
endtask
task phase_reset(input integer offset,input integer t);
 begin
  enable=0;idle(1);
  put('hf800,8'hf8);
  repeat(6) put('h4800,8'h01);
  put('h4800,0);put('h4800,3);
  put('hf800,'h78+offset);
  enable=1;idle(t);
  put('h4800,0);idle(14-t);
  if(mix.n163.modtable.mem[120+offset]!==0)$fatal(1,"phase byte %d lost at %d",offset,t);
 end
endtask
task put(input [15:0] a,input [7:0] v);
 cpu(a,v,1);
endtask
task idle(input integer n);
 repeat(n) cpu(0,0,0);
endtask
task sound(input [6:0] a,input [7:0] v);
 begin put('hf800,a);put('h4800,v);end
endtask
task restore_test;
 integer j;
 reg [63:0] regs[0:4];
 reg [7:0] mem[0:127];
 reg [15:0] result;
 reg [23:0] expected;
 begin
  // Capture between the low and middle phase byte writes.
  idle(8);ssactive=1;
  for(j=0;j<5;j=j+1)begin
   ssaddr=48+j;#1;regs[j]=ssout;
  end
  for(j=0;j<128;j=j+1)begin
   ssramaddr=j;repeat(3) @(negedge clk);mem[j]=ssramout;
  end
  ssactive=0;idle(52);result=mixed;
  expected={mix.n163.modtable.mem[125],mix.n163.modtable.mem[123],mix.n163.modtable.mem[121]};
  put('he000,'h40);sound('h7f,0);sound('h7d,0);
  ssactive=1;ssramwrite=1;
  for(j=0;j<128;j=j+1)begin
   ssramaddr=j;ssramdata=mem[j];@(negedge clk);
  end
  ssramwrite=0;sswrite=1;
  for(j=0;j<5;j=j+1)begin
   ssaddr=48+j;ssin=regs[j];@(negedge clk);
  end
  sswrite=0;load=1;@(negedge clk);load=0;ssactive=0;
  idle(52);
  if(mixed!==result || {mix.n163.modtable.mem[125],mix.n163.modtable.mem[123],mix.n163.modtable.mem[121]}!==expected)
   $fatal(1,"savestate mismatch");
  $display("PASS mid-voice savestate");
 end
endtask
task oscillator(input integer len,input integer freq,input integer frames);
 integer k,p,expected,s,actual;
 begin
  enable=0;idle(1);
  put('hf800,8'hf8);
  put('h4800,freq);put('h4800,0);
  put('h4800,freq>>8);put('h4800,0);
  put('h4800,(256-len)|(freq>>16));put('h4800,0);
  put('h4800,0);put('h4800,3);
  enable=1;p=0;
  for(k=0;k<frames;k=k+1)begin
   idle(15);
   p=(p+freq)%(len*65536);
   actual={mix.n163.modtable.mem[125],mix.n163.modtable.mem[123],mix.n163.modtable.mem[121]};
   if(actual!==p) $fatal(1,"length %d frame %d phase %x expected %x",len,k,actual,p);
   s=mix.n163.modtable.mem[p>>17];
   s=(s>>((p>>16 & 1)*4))&15;
   expected=32768-(s-8)*3*256/2;
   if(mixed!==expected[15:0]) $fatal(1,"mix %d expected %d",mixed,expected);
  end
  $display("PASS length=%0d increment=%0d updates=%0d",len,freq,frames);
 end
endtask
integer i;
initial begin
 load=1;idle(1);load=0;
 put('he800,'hc1);
 for(i=0;i<8;i=i+1)begin
  put('h8000+2048*i,i);ppu=i*1024;ram=1;#1;
  if({we,ciram,ca[17:10]}!=={2'b10,i[7:0]})$fatal(1,"CHR RAM %d",i);
  ram=0;#1;
  if(we!==0)$fatal(1,"CHR ROM write");
 end
 ram=1;put('hc000,'he1);ppu='h2000;#1;
 if({we,ciram,ca[10]}!==3'b011)$fatal(1,"CIRAM nametable");
 put('he800,1);put('h8000,'he0);ppu=0;#1;
 if({we,ciram}!==2'b01)$fatal(1,"CIRAM pattern");
 put('he800,'hc1);#1;
 if({we,ciram}!==2'b10)$fatal(1,"CIRAM disabled");
 $display("PASS CHR RAM/ROM/CIRAM");
 put('hf800,'h80);
 for(i=0;i<96;i=i+1) put('h4800,i*37);
 for(i=0;i<96;i=i+1) if(mix.n163.modtable.mem[i]!==((i*37)&255))$fatal(1,"auto inc");
 put('hf800,'h80);
 for(i=0;i<96;i=i+1)begin
  cpu('h4800,0,0);repeat(2) @(negedge clk);
  if(dout!==((i*37)&255))$fatal(1,"read auto increment %d",i);
 end
 $display("PASS auto increment");
 oscillator(64,16380,540);
 restore_test();
 oscillator(32,65536,100);
 oscillator(4,262143,50);
 oscillator(60,151234,200);
 oscillator(256,210985,200);
 for(i=1;i<=8;i=i+1)polyphony(i);
 for(i=2;i<=7;i=i+1)phase_reset(1,i);
 for(i=4;i<=8;i=i+1)phase_reset(3,i);
 for(i=6;i<=9;i=i+1)phase_reset(5,i);
 $display("PASS CPU phase reset during playback");
 put('he000,'h40);idle(30);
 if(mixed!==16'h8000 || mix.n163.modtable.mem[125]!==0)$fatal(1,"disable");
 put('he000,0);idle(30);
 if(mixed===16'h8000)$fatal(1,"resume");
 enable=0;idle(1);
 sound('h7c,'he0);sound('h7d,200);sound('h78,0);sound('h7a,0);
 enable=1;idle(15);
 if(mix.n163.modtable.mem[125]!==8)$fatal(1,"shortened waveform");
 idle(6);put('he000,'h40);sound('h7d,17);put('he000,0);idle(15);
 if(mix.n163.modtable.mem[125]!==17)$fatal(1,"phase change while disabled");
 $display("PASS length change and disabled phase writes");
 for(i=1;i<=2;i=i+1)begin
  sub=i;idle(1);sound('h7d,'hfe);idle(60);
  if(mixed!==16'h8000 || mix.n163.modtable.mem[125]!==8'hfe)$fatal(1,"silent submapper");
 end
 $display("PASS silent submappers preserve RAM");
 $display("PASS all");$finish;
end
endmodule

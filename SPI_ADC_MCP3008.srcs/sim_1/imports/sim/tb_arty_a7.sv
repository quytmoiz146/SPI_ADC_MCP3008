`timescale 1ns/1ps

module tb_arty_a7;
    bit clk,btn0,miso;
    bit [3:0] sw;
    wire cs,sck,mosi;
    always #5 clk=~clk;
    arty_a7_top #(.FILTER_CYCLES(4)) dut (
        .clk(clk),.sw(sw),.btn0(btn0),
        .adc_cs_n(cs),.adc_sclk(sck),.adc_mosi(mosi),.adc_miso(miso));
    integer n,k;
    time t, last_cs;
    reg [23:0] tx;
    reg [9:0] sample;
    reg [79:0] expected;
    reg [2:0] ch;
    initial begin
        expected=0;
        repeat(8) @(negedge clk);
        sw=1;
        repeat(15) @(negedge clk);
        // A short pulse must not start a scan.
        btn0=1;
        repeat(2) @(negedge clk);
        btn0=0;
        repeat(15) begin
            @(negedge clk);
            if(cs!==1 || dut.busy!==0 || sck!==0) $fatal(1,"Idle/filter");
        end
        btn0=1;
        for(n=0;n<16;n=n+1) begin
            @(negedge cs);
            if(n>0 && $time-last_cs<300) $fatal(1,"CS gap");
            if(sck!==0) $fatal(1,"CPOL");
            t=$time;
            tx=0;
            for(k=23;k>=0;k=k-1) begin
                @(posedge sck);
                if(cs!==0 || $time-t!=500) $fatal(1,"Rising edge");
                t=$time;
                tx={tx[22:0],mosi};
                // Decode actual DIN, including the channel, before driving DOUT.
                if(k==12) begin
                    ch=tx[2:0];
                    sample={ch,ch,ch,ch[0]};
                    if(n>=8) sample=~sample;
                end
                @(negedge sck);
                if($time-t!=500) $fatal(1,"Falling edge");
                t=$time;
                if(k>0 && k<=10) miso=sample[k-1];
                else miso=0;
                if(k==2 && (n==1 || n==5)) btn0=0;
                if(k==16 && (n==3 || n==15)) btn0=1;
                if(k==10 && n==0) sw[3:1]=5;
                if(k==5 && n==0 && (dut.sel!==5 || dut.scan_enable!==1))
                    $fatal(1,"Switch while scanning");
            end
            last_cs=$time;
            #1;
            if(cs!==1 || tx!={8'h01,1'b1,n[2:0],12'b0}) $fatal(1,"Command %h",tx);
            expected[ch*10 +: 10]=sample;
            repeat(3) @(negedge clk);
            if(dut.adc_data!==expected || dut.channel_valid!==(8'b1<<ch)
               || dut.frame_valid!==(ch==7)) $fatal(1,"Data/valid");
            $display("TX=%h CH%0d ADC=%0d time=%0t",tx,ch,sample,$time);
            @(negedge clk);
            if(dut.frame_valid!==0 || dut.channel_valid!==0) $fatal(1,"Pulse width");
            if(n==3 || n==15) begin
                repeat(65) begin
                    @(negedge clk);
                    if(cs!==1) $fatal(1,"Extra transaction");
                end
                if(dut.busy!==0) $fatal(1,"Stop");
                btn0=0;
                repeat(15) @(negedge clk);
                if(dut.scan_enable!==0 || cs!==1) $fatal(1,"Button release");
                if(n==3) btn0=1;
            end
        end
        for(n=0;n<8;n=n+1) begin
            sw[3:1]=n[2:0];
            repeat(12) @(negedge clk);
            if(cs!==1 || dut.scan_enable!==0 || dut.selected_adc!==expected[n*10 +: 10] || dut.sel!==n[2:0]) $fatal(1,"ILA data");
        end
        btn0=1;
        @(posedge sck);
        @(negedge clk);
        sw=0;
        repeat(5) @(negedge clk);
        if(cs!==1 || sck!==0 || dut.adc_data!==0 || dut.busy!==0 || dut.selected_adc!==0)
            $fatal(1,"Reset");
        sw=1; // BTN0 remains held through reset
        repeat(30) @(negedge clk);
        if(cs!==1 || dut.scan_enable!==0) $fatal(1,"Held through reset");
        btn0=0;
        repeat(15) @(negedge clk);
        if(cs!==1 || dut.scan_enable!==0) $fatal(1,"Release after reset");
        $display("PASS: BTN0 toggle, hold, release, switch independence, reset lockout");
        $display("PASS: 16 conversions, 8 full-width ADC selections, filter, stop/resume, reset");
        $finish;
    end
    initial #600000 $fatal(1,"Timeout");
endmodule

`timescale 1ns / 1ps
module tb_mmio;
    reg clk=0, rst_n=0, mmio_valid=0, dmem_write=0;
    reg [31:0] addr=0,wdata=0;
    reg [3:0] wstrb=0;
    reg [14:0] sw_sync=15'h25;
    reg [4:0] key_level=5'h12;
    wire [14:0] led_reg;
    wire [15:0] seg_reg;
    wire [31:0] test_status,mmio_rdata;
    wire mmio_ready,mmio_error;
    mmio dut(.*);
    always #5 clk=~clk;
    localparam BASE = 32'h40000000;
    task transaction;
        input [31:0] address;
        input wr;
        input [31:0] data;
        input [3:0] strobe;
        input err;
        reg [62:0] saved;
        begin
            @(negedge clk);
            saved={led_reg,seg_reg,test_status};
            addr=address;
            wdata=data;
            wstrb=strobe;
            mmio_valid=1;
            dmem_write=wr;
            @(posedge clk);#1;
            if(mmio_ready!==1 || mmio_error!==err) $fatal(1,"bad response at %h",addr);
            if({led_reg,seg_reg,test_status}!==saved) $fatal(1,"early update");
            if(!wr && !err && mmio_rdata!==data) $fatal(1,"read at %h got %h, expected %h",addr,mmio_rdata,data);
            @(posedge clk);#1;
            mmio_valid=0;
            if(mmio_ready!==0 || mmio_error!==0) $fatal(1,"bad return");
            if((err || !wr) && {led_reg,seg_reg,test_status}!==saved) $fatal(1,"spurious update");
        end
    endtask
    initial begin
        repeat(2) @(posedge clk);
        #1;
        rst_n=1;
        transaction(BASE,0,'h25,0,0);
        transaction(BASE+4,0,'h12,0,0);
        transaction(BASE+8,1,'h25,15,0);
        transaction(BASE+8,0,'h25,0,0);
        transaction(BASE+8,1,'hffff_ff00,2,0);
        transaction(BASE+8,0,'h7f25,0,0);
        transaction(BASE+8,1,'hffff_ffff,12,0);
        transaction(BASE+8,0,'h7f25,0,0);
        transaction(BASE+12,1,'h1234,15,0);
        transaction(BASE+12,1,'hAB00,2,0);
        transaction(BASE+12,0,'hAB34,0,0);
        transaction(BASE+16,1,'h600d600d,15,0);
        transaction(BASE+16,1,'hdeadbeef,5,0);
        transaction(BASE+16,0,'h60ad60ef,0,0);
        transaction(BASE,1,0,15,1);
        transaction(BASE+4,1,0,15,1);
        transaction(BASE+20,0,0,0,1);
        transaction(BASE+1,1,'h78,15,1);
        transaction('h50000008,1,1,15,1);
        @(negedge clk);
        mmio_valid=1;dmem_write=1;addr=BASE+8;wdata=1;wstrb=15;
        @(posedge clk);#1;
        rst_n=0;
        @(posedge clk);#1;
        if ({led_reg,seg_reg,test_status,mmio_ready,mmio_error}!==0) $fatal(1,"bad reset");
        $display("PASS tb_mmio: 19 transactions plus reset during write");
        $finish;
    end
endmodule

`timescale 1ns / 1ps

module tb_memory;
    reg clk=0, rst_n=0;
    always #5 clk=~clk;
    reg iv=0, dv=0, wr=0;
    reg [31:0] ia=0, da=0, wd=0;
    reg [3:0] mask=0;
    wire ir, ie, dr, de;
    wire [31:0] idata, ddata;
    imem_rom u_rom(.clk(clk),.rst_n(rst_n),.imem_valid(iv),.addr(ia),.imem_ready(ir),.imem_error(ie),.ir(idata));
    dmem_ram u_ram(.clk(clk),.rst_n(rst_n),.dmem_valid(dv),.dmem_write(wr),.addr(da),.wdata(wd),.wstrb(mask),.dmem_ready(dr),.dmem_error(de),.rdata(ddata));

    task rom_request(input [31:0] a, input e, input [31:0] expect_data);
        @(negedge clk); iv=1; ia=a;
        @(posedge clk); #1;
        if (ir !== 1'b1 || ie !== e || idata !== expect_data)
            $fatal(1,"ROM response mismatch at %h", a);
        @(posedge clk); #1;
        if (ir !== 1'b0) $fatal(1,"ROM ready held after handshake");
        @(negedge clk); iv=0;
    endtask

    task ram_request(input [31:0] a, input w, input [31:0] v, input [3:0] m, input e, input [31:0] expect_data);
        reg [31:0] previous;
        @(negedge clk); dv=1; da=a; wr=w; wd=v; mask=m;
        previous=u_ram.ram[a[13:2]];
        @(posedge clk); #1;
        if (dr !== 1'b1 || de !== e || (!w && ddata !== expect_data))
            $fatal(1,"RAM response mismatch at %h",a);
        if (w && u_ram.ram[a[13:2]] !== previous)
            $fatal(1,"Store wrote before handshake");
        @(posedge clk); #1;
        if (dr !== 1'b0) $fatal(1,"RAM ready held after handshake");
        @(negedge clk); dv=0;
    endtask

    initial begin
        repeat(2) @(negedge clk); rst_n=1;
        rom_request(0,0,32'h00500093);
        ram_request(32'h10000000,0,0,0,0,32'hCAFEBABE);
        rom_request(4,0,32'h00108113);
        rom_request(2,1,0);
        rom_request(32'h00004000,1,0);
        ram_request(32'h10000000,1,32'h11223344,4'b1111,0,0);
        ram_request(32'h10000000,1,32'hAABBCCDD,4'b1010,0,0);
        ram_request(32'h10000000,0,0,0,0,32'hAA22CC44);
        ram_request(32'h10004000,1,0,4'b1111,1,0);
        ram_request(32'h10000002,1,0,4'b1111,1,0);
        ram_request(32'h10000000,0,0,0,0,32'hAA22CC44);
        @(negedge clk); dv=1; da=32'h10000000; wr=1; wd=0; mask=4'b1111;
        @(posedge clk); #1;
        if (dr !== 1'b1) $fatal(1,"Expected pending write");
        @(negedge clk); rst_n=0;
        @(posedge clk); #1;
        if (dr !== 1'b0 || u_ram.ram[0] !== 32'hAA22CC44)
            $fatal(1,"Reset did not cancel pending write");
        $display("PASS: ROM and RAM handshakes, byte strobes, address errors, reset cancellation");
        $finish;
    end
    initial begin #1000; $fatal(1,"Timeout"); end
endmodule

`timescale 1ns / 1ps
module tb_board;
    reg clk=0;
    reg [15:0] sw=16'h92ab;
    reg [4:0] key=0;
    wire [15:0] led;
    wire [6:0] seg;
    wire [3:0] an;
    wire dp;
    always #5 clk=~clk;
    fpga_top #(.DEBOUNCE_CYCLES(6), .SCAN_CYCLES(8)) dut(.*);
    integer mask=0;
    time t0;
    task tick;
        begin @(posedge dut.cpu_clk); #1; end
    endtask
    initial begin
        #150000;
        $fatal(1,"board timeout locked=%b rst=%b pc=%h led=%h key=%b", dut.locked,dut.rst_n,dut.u_soc_top.pc,led,dut.key_level);
    end
    initial begin
        wait (dut.locked === 1);
        repeat(6) tick;
        if(led !== 0 || an !== 15 || dut.rst_n !== 0) $fatal(1,"reset");
        t0=$time;
        repeat(8) tick;
        if($time-t0 != 320) $fatal(1,"clock period %0t",$time-t0);
        sw[15]=0;
        wait (dut.rst_n === 1);
        repeat(3) tick;
        if (dut.sw_sync!==15'h12ab) $fatal(1,"switch sync");
        key=5'b00001;
        repeat(3) tick;
        key=0;
        repeat(10) begin
            tick;
            if(dut.key_level!==0) $fatal(1,"debounce");
        end
        key=5'b10010;
        repeat(10) tick;
        if(dut.key_level!==5'b10010) $fatal(1,"button press");
        wait(dut.u_soc_top.test_status===32'h12);
        if (led !==16'h12ab || dut.seg_reg !== 16'h12ab) $fatal(1,"demo led=%h seg=%h",led,dut.seg_reg);
        repeat(40) tick;
        repeat(40) begin
            tick;
            if (dp!==1) $fatal(1,"dp");
            case(an)
                4'b1110: begin mask=mask|1; if(seg!==7'h03) $fatal(1,"B"); end
                4'b1101: begin mask=mask|2; if(seg!==7'h08) $fatal(1,"A"); end
                4'b1011: begin mask=mask|4; if(seg!==7'h24) $fatal(1,"2"); end
                4'b0111: begin mask=mask|8; if(seg!==7'h79) $fatal(1,"1"); end
                4'b1111: begin end
                default: $fatal(1,"invalid digit %b",an);
            endcase
        end
        if(mask!=15) $fatal(1,"scan");
        sw=16'h4123;
        key=0;
        wait(led===16'h4123 && dut.u_soc_top.test_status===0 && dut.seg_reg===16'h4123);
        sw[15]=1;
        repeat(6) tick;
        if(led!==0 || an!==15 || dut.u_soc_top.pc!==0) $fatal(1,"reset failed");
        dut.u_soc_top.u_imem_rom.rom[0]=32'h00100073;
        sw[15]=0;
        wait (led[15]===1);
        if(led!==16'h8000) $fatal(1,"trap LED");
        $display("PASS board: 25 MHz MMCM, reset, buttons, switch/RAM/LED, 12AB scan, loop, trap LED");
        $finish;
    end
endmodule

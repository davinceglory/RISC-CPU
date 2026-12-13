`timescale 1ns / 1ps
module tb_soc;
    reg clk=0, rst_n=0;
    reg [14:0] sw_sync=15'h1234;
    reg [4:0] key_level=5'b10100;
    wire [14:0] led_reg;
    wire [15:0] seg_reg;
    wire [31:0] test_status,retire_pc,retire_instr,trap_pc,trap_value;
    wire [3:0] trap_reason,bad_pc_reason;
    wire trap_valid,retire_valid,bad_pc_trap;
    wire [31:0] bad_pc_value,bad_pc_addr;
    soc_top dut(.*);
    soc_top #(.RESET_PC(32'd2)) misaligned(.clk(clk),.rst_n(rst_n),.sw_sync(sw_sync),.key_level(key_level),
        .led_reg(),.seg_reg(),.test_status(),.retire_valid(),.retire_pc(),.retire_instr(),
        .trap_valid(bad_pc_trap),.trap_reason(bad_pc_reason),.trap_pc(bad_pc_addr),.trap_value(bad_pc_value));
    always #5 clk=~clk;
    integer commits,writes,rom_reads,mmio_reads,tests=0;
    always @(posedge clk) begin
        if(!rst_n) begin commits=0; writes=0; rom_reads=0; mmio_reads=0; end
        else begin
            if(dut.imem_valid && dut.dmem_valid) $fatal(1,"instruction/data conflict");
            if(retire_valid) begin
                commits=commits+1;
                if(retire_instr !== dut.u_imem_rom.rom[retire_pc[13:2]]) $fatal(1,"commit mismatch");
            end
            if(dut.dmem_valid && dut.dmem_ready && !dut.dmem_error) begin
                if(dut.dmem_write) writes=writes+1;
                if(dut.rom_data_valid) rom_reads=rom_reads+1;
                if(dut.mmio_valid && !dut.dmem_write) mmio_reads=mmio_reads+1;
            end
            if(trap_valid && (dut.reg_we || dut.pc_we || dut.dmem_valid || dut.imem_valid || retire_valid))
                $fatal(1,"side effects while stopped");
        end
    end
    task automatic reset_cpu;
        begin
            @(negedge clk);
            rst_n=0;
            repeat(2) @(negedge clk);
            if({trap_valid,trap_reason,trap_pc,trap_value,led_reg,seg_reg,test_status} !== 0) $fatal(1,"uncleared state");
        end
    endtask
    task automatic run_until_trap(input [3:0] reason,input [31:0] pc,input [31:0] value,input integer retired,input integer stores);
        begin
            rst_n=1;
            wait (trap_valid===1);
            repeat(5) @(negedge clk);
            tests=tests+1;
            if ({trap_reason,trap_pc,trap_value} !== {reason,pc,value} || commits!=retired || writes!=stores)
                $fatal(1,"case %0d reason=%h pc=%h value=%h retire=%d writes=%d",tests,trap_reason,trap_pc,trap_value,commits,writes);
            if({bad_pc_trap,bad_pc_reason,bad_pc_addr,bad_pc_value} !== {1'b1,4'd2,32'd2,32'd2}) $fatal(1,"fetch align");
        end
    endtask
    task automatic try_fault(input [31:0] instr,input [3:0] reason,input [31:0] value);
        begin
            reset_cpu();
            dut.u_imem_rom.rom[0]=32'h400000b7;
            dut.u_imem_rom.rom[1]=instr;
            run_until_trap(reason,4,value,1,0);
        end
    endtask
    initial begin
        #50000;
        $fatal(1,"timeout");
    end
    initial begin
        reset_cpu();
        dut.u_imem_rom.rom[0]=32'h400000B7;      // lui x1, 0x40000
        dut.u_imem_rom.rom[1]=32'h100001B7;      // lui x3, 0x10000
        dut.u_imem_rom.rom[2]=32'h10002103;      // lw x2, 256(x0)  // ROM constant
        dut.u_imem_rom.rom[3]=32'h0021A023;      // sw x2, 0(x3)
        dut.u_imem_rom.rom[4]=32'h0011C203;      // lbu x4, 1(x3)
        dut.u_imem_rom.rom[5]=32'h0040A423;      // sw x4, 8(x1)
        dut.u_imem_rom.rom[6]=32'h0020A623;      // sw x2, 12(x1)
        dut.u_imem_rom.rom[7]=32'h0AB00293;      // addi x5, x0, 0xab
        dut.u_imem_rom.rom[8]=32'h005086A3;      // sb x5, 13(x1)
        dut.u_imem_rom.rom[9]=32'h00C0D303;      // lhu x6, 12(x1)
        dut.u_imem_rom.rom[10]=32'h0060A823;     // sw x6, 16(x1)
        dut.u_imem_rom.rom[11]=32'h00118383;     // lb x7, 1(x3)
        dut.u_imem_rom.rom[12]=32'h00519123;     // sh x5, 2(x3)
        dut.u_imem_rom.rom[13]=32'h0001A403;     // lw x8, 0(x3)
        dut.u_imem_rom.rom[14]=32'h0040A003;     // lw x0, 4(x1)    // access still required
        dut.u_imem_rom.rom[15]=32'h0000000F;     // fence
        dut.u_imem_rom.rom[16]=32'h00100073;     // ebreak
        dut.u_imem_rom.rom[64]=32'h1234fe56;
        run_until_trap(10,64,0,16,6);
        if (led_reg!==15'hfe || seg_reg!==16'hab56 || test_status!==32'hab56 || rom_reads!=1 || mmio_reads!=2)
            $fatal(1,"ROM, MMIO or subword error led=%h seg=%h status=%h %d %d",led_reg,seg_reg,test_status,rom_reads,mmio_reads);
        if (dut.u_datapath.u_regfile.regs[7]!==32'hffff_fffe || dut.u_datapath.u_regfile.regs[8]!==32'h00abfe56)
            $fatal(1,"RAM/extension");
        // Check the latched fault reason and the original, unaligned address.
        try_fault(32'hFFFFFFFF,1,32'hFFFFFFFF);
        try_fault(32'h0020A103,5,32'h40000002);
        try_fault(32'h002090A3,7,32'h40000001);
        try_fault(32'h0020A023,8,32'h40000000);
        try_fault(32'h0020A223,8,32'h40000004);
        try_fault(32'h00202023,8,32'h00000000);
        try_fault(32'h0150C003,6,32'h40000015);
        try_fault(32'h002001EF,4,32'h00000006);
        try_fault(32'h00308167,4,32'h40000002);
        try_fault(32'h00000073,9,32'h00000000);
        try_fault(32'h00100073,10,32'h00000000);
        reset_cpu();
        dut.u_imem_rom.rom[0]=32'h0000406F;
        run_until_trap(3,32'h4000,32'h4000,1,0);
        reset_cpu();
        dut.u_imem_rom.rom[0]=32'h900000b7;
        dut.u_imem_rom.rom[1]=32'h0010A023;
        run_until_trap(8,4,32'h90000000,1,0);
        if(dut.u_dmem_ram.ram[0] !== 32'h00abfe56) $fatal(1,"high alias writes");
        reset_cpu();
        dut.u_imem_rom.rom[0]=32'h100000b7;
        dut.u_imem_rom.rom[1]=32'h0010A023;
        rst_n=1;
        wait(dut.ram_valid && dut.ram_ready);
        @(negedge clk);
        rst_n=0;
        repeat(2) @(negedge clk);
        if(dut.u_dmem_ram.ram[0] !== 32'h00abfe56) $fatal(1,"reset on RAM write");
        $display("PASS SoC: %0d programs plus reset cancellation, all 10 trap reasons, ROM/RAM, subword, x0, FENCE and MMIO",tests);
        $finish;
    end
endmodule

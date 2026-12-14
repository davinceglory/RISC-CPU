`timescale 1ns / 1ps

module tb_bus;
    localparam [2:0] NONE = 3'b000, ROM = 3'b100, RAM = 3'b010, MMIO = 3'b001;

    reg [31:0] dmem_addr;
    reg dmem_valid, dmem_write;
    reg [2:0] ready_in, error_in;
    wire [31:0] dmem_rdata;
    wire dmem_ready, dmem_error;
    wire rom_data_valid, ram_valid, mmio_valid;
    wire [2:0] selected = {rom_data_valid, ram_valid, mmio_valid};
    integer checks;

    soc_bus dut (
        .dmem_addr      (dmem_addr),
        .dmem_valid     (dmem_valid),
        .dmem_write     (dmem_write),
        .dmem_rdata     (dmem_rdata),
        .dmem_ready     (dmem_ready),
        .dmem_error     (dmem_error),
        .rom_data_valid (rom_data_valid),
        .rom_data_rdata (32'h1234_5678),
        .rom_data_ready (ready_in[2]),
        .rom_data_error (error_in[2]),
        .ram_valid      (ram_valid),
        .ram_rdata      (32'h9abc_def0),
        .ram_ready      (ready_in[1]),
        .ram_error      (error_in[1]),
        .mmio_valid     (mmio_valid),
        .mmio_rdata     (32'h600d_600d),
        .mmio_ready     (ready_in[0]),
        .mmio_error     (error_in[0])
    );

    task automatic check_bus;
        input [2:0] target;
        input expected_ready, expected_error;
        reg [31:0] expected_data;
        begin
            #1;
            if ({selected, dmem_ready, dmem_error} !== {target, expected_ready, expected_error})
                $fatal(1, "bus addr=%h valid=%b wr=%b in_ready=%b in_err=%b got=%b/%b/%b expected=%b/%b/%b",
                       dmem_addr, dmem_valid, dmem_write, ready_in, error_in,
                       selected, dmem_ready, dmem_error, target, expected_ready, expected_error);

            if (expected_ready && !expected_error && !dmem_write) begin
                case (target)
                    ROM:  expected_data = 32'h1234_5678;
                    RAM:  expected_data = 32'h9abc_def0;
                    MMIO: expected_data = 32'h600d_600d;
                    default: $fatal(1, "successful read without a target");
                endcase
                if (dmem_rdata !== expected_data)
                    $fatal(1, "read addr=%h got=%h expected=%h", dmem_addr, dmem_rdata, expected_data);
            end
            checks = checks + 1;
        end
    endtask

    task automatic access_bus;
        input [31:0] address;
        input write_req;
        input [2:0] target;
        begin
            dmem_addr = address;
            dmem_write = write_req;
            dmem_valid = 0;
            ready_in = 3'b111;
            error_in = 3'b111;
            check_bus(NONE, 0, 0);
            dmem_valid = 1;
            if (target == NONE) begin
                ready_in = 0;
                error_in = 0;
                check_bus(NONE, 1, 1);
            end else begin
                // Inactive devices answer immediately. The selected device is still waiting.
                ready_in = ~target;
                error_in = 3'b111;
                check_bus(target, 0, 0);
                ready_in = 3'b111;
                error_in = ~target;
                check_bus(target, 1, 0);
                ready_in = target;
                error_in = target;
                check_bus(target, 1, 1);
            end
        end
    endtask

    initial begin
        checks = 0;
        access_bus(32'h0000_0000, 0, ROM);
        access_bus(32'h0000_3ffc, 0, ROM);
        access_bus(32'h0000_0000, 1, NONE);
        access_bus(32'h0000_3ffc, 1, NONE);
        access_bus(32'h0000_0002, 0, NONE);
        access_bus(32'h0000_4000, 0, NONE);
        access_bus(32'h1000_0000, 0, RAM);
        access_bus(32'h1000_0000, 1, RAM);
        access_bus(32'h1000_3ffc, 0, RAM);
        access_bus(32'h1000_3ffc, 1, RAM);
        access_bus(32'h1000_0001, 1, NONE);
        access_bus(32'h1000_4000, 1, NONE);
        access_bus(32'h0fff_fffc, 0, NONE);
        access_bus(32'h4000_0000, 0, MMIO);
        access_bus(32'h4000_0000, 1, NONE);
        access_bus(32'h4000_0004, 0, MMIO);
        access_bus(32'h4000_0004, 1, NONE);
        access_bus(32'h4000_0008, 0, MMIO);
        access_bus(32'h4000_0008, 1, MMIO);
        access_bus(32'h4000_000c, 0, MMIO);
        access_bus(32'h4000_000c, 1, MMIO);
        access_bus(32'h4000_0010, 0, MMIO);
        access_bus(32'h4000_0010, 1, MMIO);
        access_bus(32'h4000_000b, 0, NONE);
        access_bus(32'h4000_0014, 0, NONE);
        access_bus(32'h4000_0014, 1, NONE);
        access_bus(32'h8000_0000, 0, NONE);
        access_bus(32'h9000_0000, 1, NONE);
        access_bus(32'hc000_0008, 1, NONE);
        access_bus(32'hffff_fffc, 0, NONE);
        $display("PASS tb_bus %0d checks", checks);
        $finish;
    end
endmodule

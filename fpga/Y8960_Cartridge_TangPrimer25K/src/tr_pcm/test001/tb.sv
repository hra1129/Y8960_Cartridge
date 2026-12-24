module tb;
	reg clk = 1'b0;
	reg reset_n = 1'b0;
	reg enable = 1'b0;
	reg bus_cs = 1'b0;
	reg bus_address = 1'b0;
	reg bus_write = 1'b0;
	reg bus_valid = 1'b0;
	reg [7:0] bus_wdata = 8'd0;
	reg signed [7:0] sound_in = 8'sd0;
	wire [7:0] rdata [0:1];
	wire [1:0] rdata_en;
	wire [1:0] ready;
	wire signed [7:0] sound_out [0:1];
	wire [1:0] mute_off;
	integer error_count = 0;
	integer i;
	logic [7:0] cnt_before;

	always #10 clk = ~clk;
	for( genvar n = 0; n < 2; n = n + 1 ) begin: g_pcm
		tr_pcm #( .BUILTIN(n) ) u_dut (
			.clk(clk), .reset_n(reset_n), .enable(enable),
			.bus_cs(bus_cs), .bus_io(1'b1), .bus_address(bus_address), .bus_write(bus_write),
			.bus_valid(bus_valid), .bus_ready(ready[n]), .bus_wdata(bus_wdata),
			.bus_rdata(rdata[n]), .bus_rdata_en(rdata_en[n]),
			.sound_in(sound_in), .sound_out(sound_out[n]), .mute_off(mute_off[n])
		);
	end

	always @( negedge clk ) begin
		if( rdata[0] !== 8'hFF || rdata_en[0] !== 1'b0 ) begin
			$fatal(1, "Cartridge PCM must never drive readback");
		end
		if( sound_out[0] !== sound_out[1] ) begin
			$fatal(1, "BUILTIN must not change playback");
		end
	end

	task check(input string name, input condition);
		if( condition === 1'b1 ) $display("OK   : %s", name);
		else begin
			$display("ERROR: %s", name);
			error_count = error_count + 1;
		end
	endtask

	task write_port(input address, input [7:0] data);
		@( negedge clk );
		bus_cs = 1'b1;
		bus_valid = 1'b1;
		bus_write = 1'b1;
		bus_address = address;
		bus_wdata = data;
		@( negedge clk );
		bus_valid = 1'b0;
		bus_write = 1'b0;
	endtask

	task pulse_enable(input integer count);
		for( int k = 0; k < count; k = k + 1 ) begin
			@( negedge clk ); enable = 1'b1;
			@( negedge clk ); enable = 1'b0;
		end
	endtask

	task read_port(input address, input [7:0] expected);
		@( negedge clk );
		bus_cs = 1'b1;
		bus_valid = 1'b1;
		bus_write = 1'b0;
		bus_address = address;
		@( posedge clk );
		#1;
		check("Built-in PCM register read", rdata_en[1] && rdata[1] === expected);
		@( negedge clk );
		bus_valid = 1'b0;
		@( posedge clk );
		#1;
		check("Read response released", !rdata_en[1] && rdata[1] === 8'hFF);
	endtask

	initial begin
		repeat(2) @( negedge clk );
		check("Reset muted", sound_out[0] === 8'sd0 && mute_off === 2'b00 && ready === 2'b11);
		reset_n = 1'b1;
		read_port(1'b0, 8'd0);
		read_port(1'b1, 8'h80);			// level 0 = code 127: COMP = 1

		// Bus writes must work even when the audio clock enable is low.
		write_port(1'b1, 8'h02);
		check("Mute off output", mute_off === 2'b11);
		write_port(1'b0, 8'd0);
		check("Audio waits for enable", sound_out[0] === 8'sd0);
		@( negedge clk ); enable = 1'b1;
		@( negedge clk ); enable = 1'b0;
		check("Single buffer positive full scale", sound_out[0] === 8'sd127);
		read_port(1'b1, 8'h82);
		write_port(1'b0, 8'd255);
		@( negedge clk ); enable = 1'b1;
		@( negedge clk ); enable = 1'b0;
		check("Single buffer negative full scale", sound_out[0] === -8'sd128);
		write_port(1'b1, 8'h00);
		check("Mute", sound_out[0] === 8'sd0 && mute_off === 2'b00);

		@( negedge clk ); reset_n = 1'b0;
		@( negedge clk ); reset_n = 1'b1;
		write_port(1'b1, 8'h03);
		write_port(1'b0, 8'd0);
		for( i = 0; i < 1367; i = i + 1 ) begin
			@( negedge clk ); enable = 1'b1;
			@( negedge clk ); enable = 1'b0;
		end
		check("Double buffer holds until 1368th enable", sound_out[0] === 8'sd0);
		read_port(1'b0, 8'd0);
		@( negedge clk ); enable = 1'b1;
		@( negedge clk ); enable = 1'b0;
		read_port(1'b0, 8'd1);
		check("Output register still holds at buffer transfer", sound_out[0] === 8'sd0);
		@( negedge clk ); enable = 1'b1;
		@( negedge clk ); enable = 1'b0;
		check("Double buffer output after transfer", sound_out[0] === 8'sd127);
		read_port(1'b0, 8'd1);
		write_port(1'b0, 8'd0);
		read_port(1'b0, 8'd0);
		write_port(1'b1, 8'h02);
		check("BUFF=0 outputs the written data immediately", sound_out[0] === 8'sd127);
		write_port(1'b0, 8'd255);
		@( negedge clk ); enable = 1'b1;
		@( negedge clk ); enable = 1'b0;
		check("BUFF=0 output follows A4h", sound_out[0] === -8'sd128);
		write_port(1'b0, 8'd0);

		// Recording: SEL = 1, FILT = 0, SMPL = 0 (sample), MUTE off
		sound_in = 8'sd32;
		write_port(1'b1, 8'h0A);
		pulse_enable(1);
		check("Selected input path to output", sound_out[0] === 8'sd32);
		write_port(1'b0, 8'd95);
		read_port(1'b1, 8'h8A);			// level 32 = code 95
		write_port(1'b0, 8'd96);
		read_port(1'b1, 8'h0A);
		sound_in = -8'sd100;
		pulse_enable(1);
		write_port(1'b0, 8'd227);		// level -100 = code 227
		read_port(1'b1, 8'h8A);
		write_port(1'b0, 8'd228);
		read_port(1'b1, 8'h0A);
		// FILT = 1 compares the same (filtered) input
		write_port(1'b1, 8'h0E);
		pulse_enable(1);
		write_port(1'b0, 8'd227);
		read_port(1'b1, 8'h8E);
		write_port(1'b0, 8'd228);
		read_port(1'b1, 8'h0E);
		// SMPL = 1 holds the sampled level
		write_port(1'b1, 8'h1A);
		sound_in = 8'sd100;
		pulse_enable(1);
		write_port(1'b0, 8'd227);
		read_port(1'b1, 8'h9A);
		// SEL = 0 compares the D/A output: code 64 is output, then compared
		write_port(1'b1, 8'h02);
		write_port(1'b0, 8'd64);
		pulse_enable(2);
		read_port(1'b1, 8'h82);
		write_port(1'b0, 8'd65);
		read_port(1'b1, 8'h02);			// held level is still code 64 until the next sample
		pulse_enable(2);
		read_port(1'b1, 8'h82);
		write_port(1'b0, 8'd66);
		read_port(1'b1, 8'h02);

		// A4h resets the counter only while playing (SEL = 0)
		write_port(1'b1, 8'h0A);
		write_port(1'b0, 8'd0);
		cnt_before = { 6'd0, g_pcm[1].u_dut.ff_counter };
		pulse_enable(1368);
		write_port(1'b0, 8'd0);
		read_port(1'b0, (cnt_before + 8'd1) & 8'd3);
		write_port(1'b1, 8'h02);
		write_port(1'b0, 8'd0);
		read_port(1'b0, 8'd0);

		@( negedge clk ); bus_cs = 1'b0; bus_valid = 1'b1;
		@( posedge clk ); #1;
		check("Unselected read ignored", !rdata_en[1] && rdata[1] === 8'hFF);
		@( negedge clk ); bus_valid = 1'b0;
		if( error_count != 0 ) $fatal(1, "%0d test(s) failed", error_count);
		$display("OK   : all tests passed");
		$finish;
	end
endmodule

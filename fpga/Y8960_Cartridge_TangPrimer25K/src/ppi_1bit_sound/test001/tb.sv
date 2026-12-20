//
//	Test of ppi_1bit_sound.v
//
module tb ();
	localparam	clk_base = 1_000_000_000_000.0 / 42_954_540;

	reg				clk = 1'b0;
	reg				reset_n = 1'b0;
	reg				bus_cs = 1'b0;
	reg				bus_address = 1'b0;
	reg				bus_write = 1'b0;
	reg				bus_valid = 1'b0;
	reg		[7:0]	bus_wdata = 8'h00;
	wire			bus_ready;
	wire			sound_out;
	integer			error_count = 0;
	integer			high_clocks = 0;

	ppi_1bit_sound u_dut (
		.clk			( clk			),
		.reset_n		( reset_n		),
		.bus_cs			( bus_cs		),
		.bus_address	( bus_address	),
		.bus_write		( bus_write		),
		.bus_valid		( bus_valid		),
		.bus_ready		( bus_ready		),
		.bus_wdata		( bus_wdata		),
		.sound_out		( sound_out		)
	);

	always #(clk_base/2) clk = ~clk;

	always @( posedge clk ) begin
		if( sound_out ) begin
			high_clocks = high_clocks + 1;
		end
	end

	//	Make the current high pulse longer than the minimum width.
	task wait_long_pulse();
		repeat( 600 ) @( posedge clk );
	endtask

	task check( input string name, input condition );
		if( condition ) begin
			$display( "OK   : %s", name );
		end
		else begin
			$display( "ERROR: %s", name );
			error_count = error_count + 1;
		end
	endtask

	task write( input cs, input address, input [7:0] wdata );
		@( negedge clk );
		bus_cs		= cs;
		bus_address	= address;
		bus_write	= 1'b1;
		bus_valid	= 1'b1;
		bus_wdata	= wdata;
		#1;
		check( $sformatf( "bus_ready (%0d:%02h)", address, wdata ), bus_ready );
		@( negedge clk );
		bus_cs		= 1'b0;
		bus_valid	= 1'b0;
	endtask

	initial begin
		repeat( 3 ) @( posedge clk );
		#1;
		check( "reset value is 0", sound_out == 1'b0 );
		reset_n = 1'b1;

		write( 1'b1, 1'b0, 8'h80 );
		check( "AAh bit7=1", sound_out == 1'b1 );
		wait_long_pulse();
		write( 1'b1, 1'b0, 8'h7F );
		check( "AAh bit7=0 (other bits ignored)", sound_out == 1'b0 );
		write( 1'b1, 1'b1, 8'h0F );
		check( "ABh 0Fh sets bit7", sound_out == 1'b1 );
		write( 1'b1, 1'b1, 8'h0D );
		check( "ABh 0Dh (bit6 set) is ignored", sound_out == 1'b1 );
		wait_long_pulse();
		write( 1'b1, 1'b1, 8'h0E );
		check( "ABh 0Eh resets bit7", sound_out == 1'b0 );
		write( 1'b1, 1'b1, 8'h7F );
		check( "ABh 7Fh (bits6-4 don't care) sets bit7", sound_out == 1'b1 );
		wait_long_pulse();
		write( 1'b1, 1'b1, 8'h82 );
		check( "ABh mode set clears bit7", sound_out == 1'b0 );
		write( 1'b0, 1'b0, 8'h80 );
		check( "write without cs is ignored", sound_out == 1'b0 );

		//	Key click in R800 mode: 0Fh and 0Eh only a few usec apart.
		high_clocks = 0;
		write( 1'b1, 1'b1, 8'h0F );
		write( 1'b1, 1'b1, 8'h0E );
		check( "short pulse is kept high", sound_out == 1'b1 );
		repeat( 600 ) @( posedge clk );
		#1;
		check( $sformatf( "short pulse is stretched to 512 clocks (%0d)", high_clocks ), high_clocks == 512 );
		check( "short pulse ends after the minimum width", sound_out == 1'b0 );

		write( 1'b1, 1'b0, 8'h80 );
		@( negedge clk );
		bus_cs		= 1'b1;
		bus_address	= 1'b0;
		bus_write	= 1'b0;
		bus_valid	= 1'b1;
		bus_wdata	= 8'h00;
		@( negedge clk );
		bus_cs		= 1'b0;
		bus_valid	= 1'b0;
		check( "read cycle does not change bit7", sound_out == 1'b1 );
		reset_n = 1'b0;
		@( negedge clk );
		check( "reset clears bit7", sound_out == 1'b0 );

		if( error_count == 0 ) begin
			$display( "OK   : all tests passed" );
		end
		else begin
			$display( "ERROR: %0d test(s) failed", error_count );
		end
		$finish;
	end
endmodule
// -----------------------------------------------------------------------------
//	Top-level ADPCM memory write / read-back test
//	Copyright (C)2026 Takayuki Hara (HRA!)
//	
//	 Permission is hereby granted, free of charge, to any person obtaining a 
//	copy of this software and associated documentation files (the "Software"), 
//	to deal in the Software without restriction, including without limitation 
//	the rights to use, copy, modify, merge, publish, distribute, sublicense, 
//	and/or sell copies of the Software, and to permit persons to whom the 
//	Software is furnished to do so, subject to the following conditions:
//	
//	The above copyright notice and this permission notice shall be included in 
//	all copies or substantial portions of the Software.
//	
//	The Software is provided "as is", without warranty of any kind, express or 
//	implied, including but not limited to the warranties of merchantability, 
//	fitness for a particular purpose and noninfringement. In no event shall the 
//	authors or copyright holders be liable for any claim, damages or other 
//	liability, whether in an action of contract, tort or otherwise, arising 
//	from, out of or in connection with the Software or the use or other dealings 
//	in the Software.
// -----------------------------------------------------------------------------
//	Description:
//		MSX slot -> OPL2/ADPCM (C0h/C1h or C2h/C3h) -> SRAM arbiter -> ssram -> SerialSRAM model
//		Loads N bytes in the ADPCM memory write mode (as CANCAN does), then
//		checks the SRAM contents, the CS hold time (TCSH) of every write, and
//		reads them back twice in the memory read mode.
// -----------------------------------------------------------------------------


module tb #(
	parameter BUILTIN = 0
) ();
	localparam	clk_base	= 1_000_000_000_000.0/28_636_360;	//	ps
	int				test_no;
	int				i, j;
	reg				clk;
	reg				clk_14m;
	reg				clk_50m;
	//	slot
	reg				slot_reset_n;
	reg		[15:0]	slot_a;
	wire	[7:0]	slot_d;
	reg				slot_sltsl_n;
	reg				slot_mereq_n;
	reg				slot_ioreq_n;
	reg				slot_wr_n;
	reg				slot_rd_n;
	wire			slot_wait;
	wire			slot_intr;
	wire			slot_busdir;
	//	audio
	wire			audio_mclk;
	wire			audio_bclk;
	wire			audio_lrclk;
	wire			audio_sdata;
	//	flash ROM
	wire			flash_spi_clk;
	wire			flash_spi_cs_n;
	wire	[3:0]	flash_spi_io;
	//	SRAM
	wire			sram_ce_n;
	wire			sram_sclk;
	wire	[3:0]	sram_sio;
	//	DIP S/W
	reg		[1:0]	dipsw;
	//	LED
	wire	[3:0]	led;

	//	task signals
	localparam	cpu_clk_base	= 1_000_000_000_000.0/3_579_545;	//	ps
	string			s_state;
	reg				p_slot_clk;
	reg		[7:0]	ff_slot_data;

	assign slot_d = !slot_wr_n ? ff_slot_data : 8'hZZ;

	// --------------------------------------------------------------------
	//	DUT
	// --------------------------------------------------------------------
	y8960cartridge_tangprimer25k #( .BUILTIN(BUILTIN) ) u_dut (
		.clk_28m				( clk					),
		.clk_50m				( clk					),
		.slot_reset_n			( slot_reset_n			),
		.slot_a					( slot_a				),
		.slot_d					( slot_d				),
		.slot_sltsl_n			( slot_sltsl_n			),
		.slot_mereq_n			( slot_mereq_n			),
		.slot_ioreq_n			( slot_ioreq_n			),
		.slot_wr_n				( slot_wr_n				),
		.slot_rd_n				( slot_rd_n				),
		.slot_wait				( slot_wait				),
		.slot_intr				( slot_intr				),
		.slot_busdir			( slot_busdir			),
		.audio_mclk				( audio_mclk			),
		.audio_bclk				( audio_bclk			),
		.audio_lrclk			( audio_lrclk			),
		.audio_sdata			( audio_sdata			),
		.flash_spi_clk			( flash_spi_clk			),
		.flash_spi_cs_n			( flash_spi_cs_n		),
		.flash_spi_io			( flash_spi_io			),
		.sram_ce_n				( sram_ce_n				),
		.sram_sclk				( sram_sclk				),
		.sram_sio				( sram_sio				),
		.dipsw					( dipsw					),
		.led					( led					)
	);

	// --------------------------------------------------------------------
	//	Serial Flash ROM test model
	// --------------------------------------------------------------------
	sfrom_test_model u_sfrom (
		.spi_clk				( flash_spi_clk			),
		.spi_cs_n				( flash_spi_cs_n		),
		.spi_io					( flash_spi_io			)
	);

	// --------------------------------------------------------------------
	//	Serial SRAM test model
	// --------------------------------------------------------------------
	ssram_test_model #( .VERBOSE( 0 ) ) u_ssram (
		.sclk					( sram_sclk				),
		.cs_n					( sram_ce_n				),
		.sio					( sram_sio				)
	);

	// --------------------------------------------------------------------
	//	clock
	// --------------------------------------------------------------------
	always #(clk_base/2) begin
		clk <= ~clk;
	end

	// --------------------------------------------------------------------
	//	Task
	// --------------------------------------------------------------------
	task write_io(
		input	[15:0]	address,
		input	[7:0]	wdata
	);
		fork
			//	CPU clock
			begin
				//	T1
				s_state		= "T1";
				p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	T2
				s_state		= "T2";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	TW
				s_state		= "TW";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	T3
				s_state		= "T3";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	T4
				s_state		= "T4";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	T5
				s_state		= "T5";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
			end
			//	Address
			begin
				#170ns slot_a = address;
			end
			//	/IORQ
			begin
				slot_ioreq_n = 1'b1;
				//	T1
				@( negedge p_slot_clk );
				@( posedge p_slot_clk );
				#135ns slot_ioreq_n = 1'b0;
				@( negedge p_slot_clk );
				@( negedge p_slot_clk );
				@( negedge p_slot_clk );
				#145ns slot_ioreq_n = 1'b1;
			end
			//	/WR
			begin
				slot_wr_n = 1'b1;
				//	T1
				@( negedge p_slot_clk );
				@( posedge p_slot_clk );
				#125ns slot_wr_n = 1'b0;
				@( negedge p_slot_clk );
				@( negedge p_slot_clk );
				@( negedge p_slot_clk );
				#120ns slot_wr_n = 1'b1;
			end
			//	others
			begin
				ff_slot_data	= wdata;
			end
		join
	endtask

	// --------------------------------------------------------------------
	task write_io_ex(
		input	[7:0]	address,
		input	[7:0]	wdata
	);
		fork
			//	CPU clock
			begin
				//	T1
				s_state		= "T1";
				p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	T2
				s_state		= "T2";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	TW
				s_state		= "TW";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	T3
				s_state		= "T3";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	T4
				s_state		= "T4";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	T5
				s_state		= "T5";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
			end
			//	Address
			begin
				#170ns slot_a = address;
			end
			//	/IORQ
			begin
				slot_ioreq_n = 1'b1;
				//	T1
				@( negedge p_slot_clk );
				@( posedge p_slot_clk );
				#175ns slot_ioreq_n = 1'b0;
				@( negedge p_slot_clk );
				@( negedge p_slot_clk );
				@( negedge p_slot_clk );
				#185ns slot_ioreq_n = 1'b1;
			end
			//	/WR
			begin
				slot_wr_n = 1'b1;
				//	T1
				@( negedge p_slot_clk );
				@( posedge p_slot_clk );
				#165ns slot_wr_n = 1'b0;
				@( negedge p_slot_clk );
				@( negedge p_slot_clk );
				@( negedge p_slot_clk );
				#150ns slot_wr_n = 1'b1;
			end
			//	others
			begin
				ff_slot_data	= wdata;
			end
		join
	endtask

	// --------------------------------------------------------------------
	task read_io(
		input	[15:0]	address,
		output	[7:0]	rdata
	);
		fork
			//	CPU clock
			begin
				//	T1
				s_state		= "T1";
				p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	T2
				s_state		= "T2";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	TW
				s_state		= "TW";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	T3
				s_state		= "T3";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	T4
				s_state		= "T4";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
				//	T5
				s_state		= "T5";
				#(cpu_clk_base/2) p_slot_clk	= 1'b1;
				#(cpu_clk_base/2) p_slot_clk	= 1'b0;
			end
			//	Address
			begin
				#170ns slot_a = address;
			end
			//	/IORQ
			begin
				slot_ioreq_n = 1'b1;
				//	T1
				@( negedge p_slot_clk );
				@( posedge p_slot_clk );
				#135ns slot_ioreq_n = 1'b0;
				@( negedge p_slot_clk );
				@( negedge p_slot_clk );
				@( negedge p_slot_clk );
				#145ns slot_ioreq_n = 1'b1;
			end
			//	/RD
			begin
				slot_rd_n = 1'b1;
				//	T1
				@( negedge slot_ioreq_n );
				#10ns slot_rd_n = 1'b0;
				@( posedge slot_ioreq_n );
				rdata = slot_d;
				slot_rd_n = 1'b1;
			end
		join
	endtask

	task mem_access(
		input [15:0] address, input bit write, input [7:0] wdata, output [7:0] rdata
	);
		slot_a = address;
		ff_slot_data = wdata;
		slot_sltsl_n = 1'b0;
		slot_mereq_n = 1'b0;
		#(cpu_clk_base/2);
		slot_wr_n = !write;
		slot_rd_n = write;
		#(2 * cpu_clk_base);
		rdata = slot_d;
		slot_rd_n = 1'b1;
		slot_wr_n = 1'b1;
		slot_mereq_n = 1'b1;
		slot_sltsl_n = 1'b1;
		#(cpu_clk_base/2);
	endtask

	localparam int N = 200;
	localparam [15:0] c_opl_addr = BUILTIN ? 16'h00C2 : 16'h00C0;
	localparam [15:0] c_opl_data = c_opl_addr + 16'd1;
	function automatic [7:0] pat( input int k );
		pat = (k * 37 + 5) ^ (k >> 3);
	endfunction

	task opl_w( input [7:0] r, input [7:0] v );
		write_io( c_opl_addr, r );
		write_io( c_opl_data, v );
	endtask

	task wait_bufrdy;
		logic [7:0] st;
		int t;
		t = 0;
		do begin
			read_io( c_opl_addr, st );
			t++;
			if( t > 1000 ) $fatal( 1, "BUF_RDY timeout (status=%02X)", st );
		end while( !st[3] );
	endtask

	initial begin
		logic [7:0] data;
		int errs, merrs, total;

		clk = 1; slot_reset_n = 0; slot_a = 0; slot_sltsl_n = 1; slot_mereq_n = 1;
		slot_ioreq_n = 1; slot_wr_n = 1; slot_rd_n = 1; p_slot_clk = 0; ff_slot_data = 0;
		dipsw = 2'b00;
		repeat( 4 ) @( negedge clk );
		slot_reset_n = 1;
		repeat( 100 ) @( posedge clk );
		wait( u_dut.ff_slot_connected === 1'b1 );
		wait( u_dut.w_wait_n === 1'b1 );
		repeat( 50 ) @( negedge u_dut.clk_42m );
		$display( "[INFO] boot done at %t", $time );
		if( u_dut.w_pcm_mute_off !== 1'b0 || u_dut.w_audio_l_muted !== 24'sd0 || u_dut.w_audio_r_muted !== 24'sd0 ) $fatal(1, "Y8960 output must be muted after reset");
		write_io( 16'h00A5, 8'h02 );
		write_io( 16'h00A4, 8'd0 );
		if( u_dut.w_pcm_sound_out !== 8'sd127 ) $fatal(1, "PCM write/playback integration");
		if( u_dut.w_pcm_mute_off !== 1'b1 ) $fatal(1, "PCM mute off integration");
		read_io( 16'h00A5, data );
		if( BUILTIN ) begin
			if( data[6:0] !== 7'h02 ) $fatal(1, "Built-in PCM control readback: %02h", data);
			read_io( 16'h00A4, data );
			if( data[7:2] !== 6'd0 ) $fatal(1, "Built-in PCM counter readback: %02h", data);
		end
		else begin
			if( data !== 8'hZZ ) $fatal(1, "Cartridge PCM A5h must leave slot bus Hi-Z");
			read_io( 16'h00A4, data );
			if( data !== 8'hZZ ) $fatal(1, "Cartridge PCM A4h must leave slot bus Hi-Z");
		end
		mem_access( 16'h7FE1, 1'b1, 8'h02, data );
		mem_access( 16'h7FE0, 1'b1, 8'd255, data );
		if( u_dut.w_pcm_sound_out !== -8'sd128 ) $fatal(1, "PCM MMIO write/playback integration");
		mem_access( 16'h7FE1, 1'b0, 8'd0, data );
		if( data[6:0] !== 7'h02 ) $fatal(1, "PCM MMIO control readback: %02h", data);
		mem_access( 16'h7FE0, 1'b0, 8'd0, data );
		if( data[7:2] !== 6'd0 ) $fatal(1, "PCM MMIO counter readback: %02h", data);
		mem_access( 16'h7FE1, 1'b1, 8'd0, data );
		if( u_dut.w_pcm_sound_out !== 8'sd0 ) $fatal(1, "PCM MMIO mute integration");
		if( u_dut.w_pcm_mute_off !== 1'b0 || u_dut.w_audio_l_muted !== 24'sd0 || u_dut.w_audio_r_muted !== 24'sd0 ) $fatal(1, "PCM MMIO mute must mute the whole output");
		$display( "[RESULT] PCM slot integration (BUILTIN=%0d): PASS", BUILTIN );
		//	Check the latch: sound_out keeps a short high pulse for 512 clocks.
		write_io( 16'h00AA, 8'h80 );
		if( u_dut.u_ppi_1bit_sound.ff_sound !== 1'b1 ) $fatal(1, "1bit sound AAh write integration");
		read_io( 16'h00AA, data );
		if( data !== 8'hZZ ) $fatal(1, "1bit sound AAh read must leave slot bus Hi-Z");
		read_io( 16'h00AB, data );
		if( data !== 8'hZZ ) $fatal(1, "1bit sound ABh read must leave slot bus Hi-Z");
		if( u_dut.u_ppi_1bit_sound.ff_sound !== 1'b1 ) $fatal(1, "1bit sound changed by read");
		write_io( 16'h00AB, 8'h0E );
		if( u_dut.u_ppi_1bit_sound.ff_sound !== 1'b0 ) $fatal(1, "1bit sound ABh bit reset integration");
		write_io( 16'h00AB, 8'h0F );
		if( u_dut.u_ppi_1bit_sound.ff_sound !== 1'b1 ) $fatal(1, "1bit sound ABh bit set integration");
		write_io( 16'h00AA, 8'h00 );
		if( u_dut.u_ppi_1bit_sound.ff_sound !== 1'b0 ) $fatal(1, "1bit sound AAh clear integration");
		$display( "[RESULT] 1bit sound slot integration (BUILTIN=%0d): PASS", BUILTIN );
		mem_access( 16'h7FFF, 1'b1, BUILTIN ? 8'h11 : 8'h01, data );
		mem_access( 16'h7FFF, 1'b0, 8'd0, data );
		if( data !== (BUILTIN ? 8'h11 : 8'h01) ) $fatal(1, "I/O Enabler2 selector readback: %02h", data);

		opl_w( 8'h07, 8'h01 );
		opl_w( 8'h08, 8'h00 );
		opl_w( 8'h09, 8'h00 );
		opl_w( 8'h0A, 8'h00 );
		opl_w( 8'h0B, N / 4 );
		opl_w( 8'h0C, 8'h00 );
		opl_w( 8'h10, 8'h55 );
		opl_w( 8'h11, 8'h55 );
		opl_w( 8'h12, 8'hFF );
		opl_w( 8'h07, 8'h60 );
		opl_w( 8'h04, 8'h80 );
		opl_w( 8'h04, 8'h00 );
		write_io( c_opl_addr, 8'h0F );
		for( int k = 0; k < N; k++ ) begin
			wait_bufrdy();
			write_io( c_opl_data, pat( k ) );
		end
		opl_w( 8'h07, 8'h01 );
		opl_w( 8'h04, 8'h80 );
		opl_w( 8'h04, 8'h18 );
		repeat( 200 ) @( negedge u_dut.clk_42m );

		total = 0;
		merrs = 0;
		for( int k = 0; k < N; k++ ) begin
			if( u_ssram.mem[ 19'h40000 + k ] !== pat( k ) ) begin
				if( merrs < 10 ) $display( "[MEM] %0d: %02X expected %02X", k, u_ssram.mem[ 19'h40000 + k ], pat( k ) );
				merrs++;
			end
		end
		$display( "[INFO] SRAM model mismatches: %0d / %0d", merrs, N );

		for( int pass = 0; pass < 2; pass++ ) begin
			opl_w( 8'h07, 8'h01 );
			opl_w( 8'h07, 8'h20 );
			opl_w( 8'h04, 8'h80 );
			opl_w( 8'h04, 8'h00 );
			write_io( c_opl_addr, 8'h0F );
			wait_bufrdy(); read_io( c_opl_data, data );
			wait_bufrdy(); read_io( c_opl_data, data );
			errs = 0;
			for( int k = 0; k < N; k++ ) begin
				wait_bufrdy();
				read_io( c_opl_data, data );
				if( data !== pat( k ) ) begin
					if( errs < 10 ) $display( "[RD%0d] %0d: %02X expected %02X", pass, k, data, pat( k ) );
					errs++;
				end
			end
			total += errs;
			$display( "[INFO] pass %0d read-back mismatches: %0d / %0d", pass, errs, N );
			opl_w( 8'h07, 8'h01 );
			opl_w( 8'h04, 8'h80 );
			opl_w( 8'h04, 8'h18 );
		end
		$display( "[INFO] TCSH violations: %0d", u_ssram.tcsh_errors );
		if( merrs != 0 || total != 0 || u_ssram.tcsh_errors != 0 ) begin
			$fatal( 1, "[RESULT] ADPCM memory test: FAIL" );
		end
		$display( "[RESULT] ADPCM memory test: PASS" );
		$finish;
	end

	initial begin
		#200ms;
		$fatal( 1, "timeout" );
	end
endmodule

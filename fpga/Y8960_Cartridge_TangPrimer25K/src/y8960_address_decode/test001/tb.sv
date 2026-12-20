// -----------------------------------------------------------------------------
//	Test of y8960_address_decode.v
//	Copyright (C)2026 Takayuki Hara (HRA!)
//	
//	本ソフトウェアおよび本ソフトウェアに基づいて作成された派生物は、以下の条件を
//	満たす場合に限り、再頒布および使用が許可されます。
//
//	1.ソースコード形式で再頒布する場合、上記の著作権表示、本条件一覧、および下記
//	  免責条項をそのままの形で保持すること。
//	2.バイナリ形式で再頒布する場合、頒布物に付属のドキュメント等の資料に、上記の
//	  著作権表示、本条件一覧、および下記免責条項を含めること。
//	3.書面による事前の許可なしに、本ソフトウェアを販売、および商業的な製品や活動
//	  に使用しないこと。
//
//	本ソフトウェアは、著作権者によって「現状のまま」提供されています。著作権者は、
//	特定目的への適合性の保証、商品性の保証、またそれに限定されない、いかなる明示
//	的もしくは暗黙な保証責任も負いません。著作権者は、事由のいかんを問わず、損害
//	発生の原因いかんを問わず、かつ責任の根拠が契約であるか厳格責任であるか（過失
//	その他の）不法行為であるかを問わず、仮にそのような損害が発生する可能性を知ら
//	されていたとしても、本ソフトウェアの使用によって発生した（代替品または代用サ
//	ービスの調達、使用の喪失、データの喪失、利益の喪失、業務の中断も含め、またそ
//	れに限定されない）直接損害、間接損害、偶発的な損害、特別損害、懲罰的損害、ま
//	たは結果損害について、一切責任を負わないものとします。
//
//	Note that above Japanese version license is the formal document.
//	The following translation is only for reference.
//
//	Redistribution and use of this software or any derivative works,
//	are permitted provided that the following conditions are met:
//
//	1. Redistributions of source code must retain the above copyright
//	   notice, this list of conditions and the following disclaimer.
//	2. Redistributions in binary form must reproduce the above
//	   copyright notice, this list of conditions and the following
//	   disclaimer in the documentation and/or other materials
//	   provided with the distribution.
//	3. Redistributions may not be sold, nor may they be used in a
//	   commercial product or activity without specific prior written
//	   permission.
//
//	THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
//	"AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
//	LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS
//	FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE
//	COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT,
//	INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING,
//	BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
//	LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
//	CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
//	LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN
//	ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
//	POSSIBILITY OF SUCH DAMAGE.
//
//-----------------------------------------------------------------------------

module tb ();
	localparam		clk_base		= 1_000_000_000_000.0/28_636_360;	//	ps

	//	I/O port addresses
	localparam	[7:0]	c_ssg1_io		= 8'hA0;
	localparam	[7:0]	c_ssg2_io		= 8'hA2;
	localparam	[7:0]	c_opll_io		= 8'h7C;
	localparam	[7:0]	c_opll_old_io	= 8'h7A;	//	removed 2nd MSX-MUSIC port (must be unmapped now)
	localparam	[7:0]	c_opl2_io		= 8'hC0;
	localparam	[7:0]	c_opl2_alt_io	= 8'hC2;
	localparam	[7:0]	c_timer1_io		= 8'hB0;
	localparam	[7:0]	c_timer2_io		= 8'hB2;
	localparam	[7:0]	c_opm_io		= 8'h7E;
	localparam	[7:0]	c_sysctrl_io	= 8'h45;
	localparam	[7:0]	c_unmapped_io	= 8'h00;

	//	Memory Mapped I/O addresses (no mirror)
	localparam	[15:0]	c_pcm_mio		= 16'h7FE0;
	localparam	[15:0]	c_ssg_mio		= 16'h7FF0;
	localparam	[15:0]	c_ssg_mio_mirror = 16'h3FF0;	//	mirror removed -> no decode
	localparam	[15:0]	c_opl2_mio		= 16'h7FF2;
	localparam	[15:0]	c_opl2_old_mio	= 16'h7FEE;	//	removed 2nd MSX-AUDIO window (falls back to scc)
	localparam	[15:0]	c_opll_mio		= 16'h7FF4;
	localparam	[15:0]	c_io_en1_mio	= 16'h7FF6;
	localparam	[15:0]	c_io_en1_odd	= 16'h7FF7;		//	mixer volume is handled by msx_slot
	localparam	[15:0]	c_opm_adr_mio	= 16'h7FFB;
	localparam	[15:0]	c_opm_dat_mio	= 16'h7FFC;
	localparam	[15:0]	c_opm_vol_mio	= 16'h7FFD;		//	volume is handled by msx_slot
	localparam	[15:0]	c_io_en2_mio	= 16'h7FFF;
	localparam	[15:0]	c_io_en2_even	= 16'h7FFE;		//	volume is handled by msx_slot
	localparam	[15:0]	c_normal_mem	= 16'h8000;

	//	Chip select bit order: { timer, opll, opl2, ssg, scc, opm, sysctrl, pcm }
	localparam	[7:0]	c_cs_none		= 8'b00000000;
	localparam	[7:0]	c_cs_timer		= 8'b10000000;
	localparam	[7:0]	c_cs_opll		= 8'b01000000;
	localparam	[7:0]	c_cs_opl2		= 8'b00100000;
	localparam	[7:0]	c_cs_ssg		= 8'b00010000;
	localparam	[7:0]	c_cs_scc		= 8'b00001000;
	localparam	[7:0]	c_cs_opm		= 8'b00000100;
	localparam	[7:0]	c_cs_sysctrl	= 8'b00000010;
	localparam	[7:0]	c_cs_pcm		= 8'b00000001;

	reg				clk;
	reg				reset_n;
	reg		[15:0]	bus_address;
	reg				bus_io;
	reg				bus_write;
	reg				bus_valid;
	wire			bus_ready;
	reg		[7:0]	bus_wdata;
	wire			bus_timer_cs;
	wire			bus_opll_cs;
	wire			bus_opl2_cs;
	wire			bus_ssg_cs;
	wire			bus_scc_cs;
	wire			bus_opm_cs;
	wire			bus_pcm_cs;
	reg				bus_pcm_ready = 1'b1;
	wire			bus_ppi_cs;
	reg				bus_ppi_ready = 1'b1;
	wire	[7:0]	bus_rdata;
	wire			bus_rdata_en;
	wire			bus_sysctrl_cs;
	reg				memory_io_en;
	wire		[3:0]	led;
	wire		[7:0]	chip_selects = { bus_timer_cs, bus_opll_cs, bus_opl2_cs, bus_ssg_cs, bus_scc_cs, bus_opm_cs, bus_sysctrl_cs, bus_pcm_cs };
	integer			error_count;

	// --------------------------------------------------------------------
	//	DUT
	// --------------------------------------------------------------------
	y8960_address_decode u_y8960_address_decode (
		.clk					( clk					),
		.reset_n				( reset_n				),
		.bus_address			( bus_address			),
		.bus_io					( bus_io				),
		.bus_write				( bus_write				),
		.bus_valid				( bus_valid				),
		.bus_ready				( bus_ready				),
		.bus_wdata				( bus_wdata				),
		.bus_rdata				( bus_rdata				),
		.bus_rdata_en			( bus_rdata_en			),
		.bus_timer_cs			( bus_timer_cs			),
		.bus_opll_cs			( bus_opll_cs			),
		.bus_opl2_cs			( bus_opl2_cs			),
		.bus_ssg_cs				( bus_ssg_cs			),
		.bus_scc_cs				( bus_scc_cs			),
		.bus_opm_cs				( bus_opm_cs			),
		.bus_pcm_cs				( bus_pcm_cs			),
		.bus_ppi_cs				( bus_ppi_cs			),
		.bus_sysctrl_cs			( bus_sysctrl_cs		),
		.bus_timer_ready		( 1'b1					),
		.bus_opll_ready			( 1'b1					),
		.bus_opl2_ready			( 1'b1					),
		.bus_ssg_ready			( 1'b1					),
		.bus_scc_ready			( 1'b1					),
		.bus_opm_ready			( 1'b1					),
		.bus_pcm_ready			( bus_pcm_ready			),
		.bus_ppi_ready			( bus_ppi_ready			),
		.bus_sysctrl_ready		( 1'b1					),
		.memory_io_en			( memory_io_en			),
		.led					( led					)
	);

	// --------------------------------------------------------------------
	//	clock
	// --------------------------------------------------------------------
	always #(clk_base/2) begin
		clk <= ~clk;
	end

	// --------------------------------------------------------------------
	//	check
	// --------------------------------------------------------------------
	task check(
		input string	name,
		input			condition
	);
		if( condition ) begin
			$display( "OK   : %s", name );
		end
		else begin
			$display( "ERROR: %s", name );
			error_count = error_count + 1;
		end
	endtask

	// --------------------------------------------------------------------
	//	Drive one Local BUS access for one clock and check the resulting
	//	chip select / bus_ready combination.
	// --------------------------------------------------------------------
	task access(
		input	[15:0]	address,
		input			io,
		input			write,
		input	[7:0]	wdata
	);
		bus_address	= address;
		bus_io		= io;
		bus_write	= write;
		bus_wdata	= wdata;
		bus_valid	= 1'b1;
		#1;
	endtask

	task idle();
		@( posedge clk );
		bus_valid	= 1'b0;
		bus_wdata	= 8'h00;
		#1;
		@( posedge clk );
	endtask

	task check_decode(
		input string	name,
		input	[15:0]	address,
		input			io,
		input			write,
		input	[7:0]	expected_cs
	);
		access( address, io, write, 8'h00 );
		check( $sformatf( "%s (address=%04h expected_cs=%08b actual_cs=%08b)", name, address, expected_cs, chip_selects ),
			chip_selects == expected_cs );
		if( expected_cs == c_cs_none ) begin
			check( $sformatf( "%s bus_ready == 0", name ), bus_ready == 1'b0 );
		end
		else begin
			check( $sformatf( "%s bus_ready == 1", name ), bus_ready == 1'b1 );
		end
		idle();
	endtask

	//	Same as check_decode, but does not assume a relation between the
	//	expected cs vector and bus_ready (needed for the io_en1/io_en2 mio
	//	addresses, which select no module cs yet still assert bus_ready).
	task check_cs_only(
		input string	name,
		input	[15:0]	address,
		input			io,
		input			write,
		input	[7:0]	expected_cs
	);
		access( address, io, write, 8'h00 );
		check( $sformatf( "%s (address=%04h expected_cs=%08b actual_cs=%08b)", name, address, expected_cs, chip_selects ),
			chip_selects == expected_cs );
		check( $sformatf( "%s bus_ready == 1", name ), bus_ready == 1'b1 );
		idle();
	endtask

	//	Write to the memory mapped I/O enabler registers (7FF6h / 7FFFh)
	task write_io_enabler(
		input	[15:0]	address,
		input	[7:0]	wdata
	);
		access( address, 1'b0, 1'b1, wdata );
		@( posedge clk );
		bus_valid	= 1'b0;
		#1;
		@( posedge clk );
	endtask

	//	Read 7FFFh (I/O Enabler2) and check the read data
	task check_io_en2_read(
		input string	name,
		input	[7:0]	expected
	);
		access( c_io_en2_mio, 1'b0, 1'b0, 8'h00 );
		check( $sformatf( "%s no module cs", name ), chip_selects == c_cs_none );
		check( $sformatf( "%s bus_ready == 1", name ), bus_ready == 1'b1 );
		@( posedge clk );
		bus_valid	= 1'b0;
		#1;
		check( $sformatf( "%s rdata=%02h (expected %02h)", name, bus_rdata, expected ),
			bus_rdata_en == 1'b1 && bus_rdata == expected );
		@( posedge clk );
		#1;
		check( $sformatf( "%s rdata_en released", name ), bus_rdata_en == 1'b0 && bus_rdata == 8'hFF );
	endtask

	// --------------------------------------------------------------------
	//	Test bench
	// --------------------------------------------------------------------
	initial begin
		clk				= 0;
		reset_n			= 1'b0;
		bus_address		= 16'h0000;
		bus_io			= 1'b0;
		bus_write		= 1'b0;
		bus_valid		= 1'b0;
		bus_wdata		= 8'h00;
		memory_io_en	= 1'b0;
		error_count		= 0;

		@( posedge clk );
		@( posedge clk );
		reset_n			= 1'b1;
		@( posedge clk );
		@( posedge clk );

		// --------------------------------------------------------------------
		//	Before enabling the I/O ports, every I/O access must be rejected
		//	(no module selected, bus_ready stays low).
		// --------------------------------------------------------------------
		check_decode( "ssg io (default disabled)",  { 8'h00, c_ssg1_io }, 1'b1, 1'b1, c_cs_none );
		check_decode( "opll io (default disabled)", { 8'h00, c_opll_io }, 1'b1, 1'b1, c_cs_none );
		check_decode( "opl2 io (disabled)",   { 8'h00, c_opl2_io }, 1'b1, 1'b1, c_cs_none );
		check_decode( "timer io (disabled)",  { 8'h00, c_timer1_io }, 1'b1, 1'b1, c_cs_none );
		check_decode( "opm io (disabled)",    { 8'h00, c_opm_io }, 1'b1, 1'b1, c_cs_none );
		//	sysctrl and undecoded I/O ports do not depend on the enabler
		access( 16'h12A4, 1'b1, 1'b1, 8'h00 );
		check( "PCM A4h write always selected (upper address ignored)", bus_pcm_cs && bus_ready );
		bus_pcm_ready = 1'b0;
		#1;
		check( "PCM ready aggregation", bus_pcm_cs && !bus_ready );
		bus_pcm_ready = 1'b1;
		idle();
		check( "PCM idle not selected", !bus_pcm_cs );
		access( 16'h00A5, 1'b1, 1'b0, 8'h00 );
		check( "PCM A5h read always selected", bus_pcm_cs && bus_ready );
		idle();
		access( 16'h00A4, 1'b0, 1'b1, 8'h00 );
		check( "PCM memory access not selected", !bus_pcm_cs && bus_scc_cs );
		idle();
		access( 16'h00A6, 1'b1, 1'b1, 8'h00 );
		check( "PCM adjacent port not selected", !bus_pcm_cs && !bus_ready );
		idle();
		access( 16'h12AA, 1'b1, 1'b1, 8'h80 );
		check( "PPI AAh write always selected (upper address ignored)", bus_ppi_cs && bus_ready );
		bus_ppi_ready = 1'b0;
		#1;
		check( "PPI ready aggregation", bus_ppi_cs && !bus_ready );
		bus_ppi_ready = 1'b1;
		idle();
		access( 16'h00AB, 1'b1, 1'b1, 8'h0F );
		check( "PPI ABh write selected", bus_ppi_cs && bus_ready );
		idle();
		access( 16'h00AA, 1'b1, 1'b0, 8'h00 );
		check( "PPI AAh read not answered", !bus_ppi_cs && !bus_ready && !bus_rdata_en );
		idle();
		access( 16'h00AB, 1'b1, 1'b0, 8'h00 );
		check( "PPI ABh read not answered", !bus_ppi_cs && !bus_ready && !bus_rdata_en );
		idle();
		access( 16'h00AA, 1'b0, 1'b1, 8'h00 );
		check( "PPI memory access not selected", !bus_ppi_cs && bus_scc_cs );
		idle();
		access( 16'h00A9, 1'b1, 1'b1, 8'h00 );
		check( "PPI adjacent port A9h not selected", !bus_ppi_cs && !bus_ready );
		idle();

		check_decode( "sysctrl io",           { 8'h00, c_sysctrl_io },   1'b1, 1'b1, c_cs_sysctrl );
		check_decode( "unmapped io",          { 8'h00, c_unmapped_io },  1'b1, 1'b1, c_cs_none );

		//	memory_io_en = 0 (RAM Mode = 1 and BANK1 = RAM bank): MMIO falls through to memory.
		check_decode( "7FE0h write with memory_io_en=0", c_pcm_mio, 1'b0, 1'b1, c_cs_scc );
		check_decode( "7FE1h read with memory_io_en=0", c_pcm_mio + 16'd1, 1'b0, 1'b0, c_cs_scc );
		check_decode( "7FF6h with memory_io_en=0", c_io_en1_mio, 1'b0, 1'b1, c_cs_scc );
		check_decode( "7FFFh with memory_io_en=0", c_io_en2_mio, 1'b0, 1'b1, c_cs_scc );
		check_decode( "7FF0h with memory_io_en=0", 16'h7FF0, 1'b0, 1'b1, c_cs_scc );
		check_decode( "7FFBh with memory_io_en=0", c_opm_adr_mio, 1'b0, 1'b1, c_cs_scc );
		check_decode( "opll io (still disabled)", { 8'h00, c_opll_io }, 1'b1, 1'b1, c_cs_none );
		check_decode( "ssg io (still disabled)",  { 8'h00, c_ssg1_io }, 1'b1, 1'b1, c_cs_none );

		// --------------------------------------------------------------------
		//	Enable every I/O port through the memory mapped enabler registers.
		//	This also exercises the mio address decode for c_io_en1 / c_io_en2.
		// --------------------------------------------------------------------
		memory_io_en	= 1'b1;
		check_io_en2_read( "7FFFh read (reset value)", 8'h00 );
		write_io_enabler( c_io_en1_mio, 8'b0000_0001 );	//	opll_io_en
		write_io_enabler( c_io_en2_mio, 8'b1000_0111 );	//	opl2, ssg, opm, timer
		check_io_en2_read( "7FFFh read (all enabled)", 8'b1000_0111 );

		// --------------------------------------------------------------------
		//	I/O port decode (now enabled)
		// --------------------------------------------------------------------
		check_decode( "ssg1 io",     { 8'h00, c_ssg1_io   }, 1'b1, 1'b1, c_cs_ssg );
		check_decode( "ssg2 io",     { 8'h00, c_ssg2_io   }, 1'b1, 1'b0, c_cs_ssg );
		check_decode( "opll io",     { 8'h00, c_opll_io   }, 1'b1, 1'b1, c_cs_opll );
		check_decode( "opll io odd", { 8'h00, c_opll_io + 8'd1 }, 1'b1, 1'b0, c_cs_opll );
		check_decode( "opll old io", { 8'h00, c_opll_old_io }, 1'b1, 1'b1, c_cs_none );
		check_decode( "opl2 io",     { 8'h00, c_opl2_io   }, 1'b1, 1'b1, c_cs_opl2 );
		check_decode( "opl2 alternate io not selected", { 8'h00, c_opl2_alt_io }, 1'b1, 1'b1, c_cs_none );
		check_decode( "timer1 io",   { 8'h00, c_timer1_io }, 1'b1, 1'b1, c_cs_timer );
		check_decode( "timer2 io",   { 8'h00, c_timer2_io }, 1'b1, 1'b0, c_cs_timer );
		check_decode( "opm io",      { 8'h00, c_opm_io    }, 1'b1, 1'b1, c_cs_opm );
		check_decode( "opm io odd",  { 8'h00, c_opm_io + 8'd1 }, 1'b1, 1'b0, c_cs_opm );
		check_decode( "sysctrl io",  { 8'h00, c_sysctrl_io },1'b1, 1'b1, c_cs_sysctrl );
		check_decode( "unmapped io", { 8'h00, c_unmapped_io},1'b1, 1'b1, c_cs_none );

		// --------------------------------------------------------------------
		//	Memory mapped I/O decode (memory_io_en=1)
		// --------------------------------------------------------------------
		check_decode( "7FE0h PCM write", c_pcm_mio, 1'b0, 1'b1, c_cs_pcm );
		check_decode( "7FE0h PCM read", c_pcm_mio, 1'b0, 1'b0, c_cs_pcm );
		check_decode( "7FE1h PCM write", c_pcm_mio + 16'd1, 1'b0, 1'b1, c_cs_pcm );
		check_decode( "7FE1h PCM read", c_pcm_mio + 16'd1, 1'b0, 1'b0, c_cs_pcm );
		check_decode( "7FE2h write->scc", c_pcm_mio + 16'd2, 1'b0, 1'b1, c_cs_scc );
		check_decode( "ssg mio",         c_ssg_mio,        1'b0, 1'b1, c_cs_ssg );
		check_decode( "ssg mio (mirror removed)",c_ssg_mio_mirror, 1'b0, 1'b1, c_cs_scc );
		check_decode( "opl2 mio",        c_opl2_mio,       1'b0, 1'b1, c_cs_opl2 );
		check_decode( "opl2 old mio",    c_opl2_old_mio,   1'b0, 1'b1, c_cs_scc );
		check_decode( "opll mio",        c_opll_mio,       1'b0, 1'b1, c_cs_opll );
		check_cs_only( "io_en1 mio",     c_io_en1_mio,     1'b0, 1'b1, c_cs_none );	//	io_en_cs is not exposed as a module cs
		check_cs_only( "7FF7h no SCC",   c_io_en1_odd,     1'b0, 1'b1, c_cs_none );
		check_cs_only( "7FFEh no SCC",   c_io_en2_even,    1'b0, 1'b1, c_cs_none );
		check_decode( "opm address mio", c_opm_adr_mio,   1'b0, 1'b1, c_cs_opm );
		check_decode( "opm data mio",    c_opm_dat_mio,    1'b0, 1'b1, c_cs_opm );
		check_cs_only( "7FFDh no SCC",   c_opm_vol_mio,    1'b0, 1'b1, c_cs_none );
		check_decode( "opm data mio read->scc", c_opm_dat_mio, 1'b0, 1'b0, c_cs_scc );
		check_decode( "7FEFh write->scc", 16'h7FEF, 1'b0, 1'b1, c_cs_scc );
		check_decode( "7FF0h write->ssg",  16'h7FF0, 1'b0, 1'b1, c_cs_ssg );
		check_cs_only( "io_en2 mio",     c_io_en2_mio,     1'b0, 1'b1, c_cs_none );	//	io_en_cs is not exposed as a module cs

		//	io_en1/io_en2 exact addresses select the internal enabler (bus_ready
		//	must be asserted immediately even though no module cs is active).
		access( c_io_en1_mio, 1'b0, 1'b1, 8'h00 );
		check( "io_en1 mio bus_ready == 1", bus_ready == 1'b1 );
		idle();
		access( c_io_en2_mio, 1'b0, 1'b1, 8'h00 );
		check( "io_en2 mio bus_ready == 1", bus_ready == 1'b1 );
		idle();

		write_io_enabler( c_io_en2_mio, 8'b0111_1110 );	//	unused bits are read as 0
		check_io_en2_read( "7FFFh read (opl2_sel, ssg, opm)", 8'b0001_0110 );
		check_decode( "C2h disabled by bit0 despite bit4=1", 16'h00C2, 1'b1, 1'b1, c_cs_none );
		write_io_enabler( c_io_en2_mio, 8'h11 );
		check_decode( "C2h selected by bit4=1", 16'h12C2, 1'b1, 1'b1, c_cs_opl2 );
		check_decode( "C3h selected by bit4=1", 16'h34C3, 1'b1, 1'b0, c_cs_opl2 );
		check_decode( "C0h disconnected by bit4=1", 16'h00C0, 1'b1, 1'b0, c_cs_none );
		check_decode( "C1h disconnected by bit4=1", 16'h00C1, 1'b1, 1'b1, c_cs_none );
		check_decode( "OPL2 MMIO unchanged by bit4=1", c_opl2_mio + 16'd1, 1'b0, 1'b1, c_cs_opl2 );
		write_io_enabler( c_io_en2_mio, 8'b1000_0001 );
		check_io_en2_read( "7FFFh read (timer, opl2)", 8'b1000_0001 );
		check_decode( "C1h restored by bit4=0", 16'h00C1, 1'b1, 1'b1, c_cs_opl2 );
		check_decode( "7FFEh read->scc", 16'h7FFE, 1'b0, 1'b0, c_cs_scc );
		check_decode( "7FF6h read->scc", c_io_en1_mio, 1'b0, 1'b0, c_cs_scc );

		//	7FFFh bit2=0 disables only the OPM I/O port; MMIO stays available.
		write_io_enabler( c_io_en2_mio, 8'b1000_0011 );
		check_decode( "opm io (disabled again)", { 8'h00, c_opm_io }, 1'b1, 1'b1, c_cs_none );
		check_decode( "opm data mio (io disabled)", c_opm_dat_mio, 1'b0, 1'b1, c_cs_opm );
		check_decode( "ssg1 io (still enabled)", { 8'h00, c_ssg1_io }, 1'b1, 1'b1, c_cs_ssg );

		// --------------------------------------------------------------------
		//	Reads to the mio window and accesses without memory_io_en must fall
		//	back to the normal (SCC) memory access.
		// --------------------------------------------------------------------
		check_decode( "ssg mio read->scc", c_ssg_mio, 1'b0, 1'b0, c_cs_scc );

		memory_io_en	= 1'b0;
		check_decode( "ssg mio (io_en=0)->scc", c_ssg_mio, 1'b0, 1'b1, c_cs_scc );
		check_decode( "7FFFh read (io_en=0)->scc", c_io_en2_mio, 1'b0, 1'b0, c_cs_scc );
		check( "7FFFh read (io_en=0) no rdata", bus_rdata_en == 1'b0 );
		memory_io_en	= 1'b1;

		// --------------------------------------------------------------------
		//	Normal memory access always selects SCC
		// --------------------------------------------------------------------
		check_decode( "normal mem write->scc", c_normal_mem, 1'b0, 1'b1, c_cs_scc );
		check_decode( "normal mem read->scc",  c_normal_mem, 1'b0, 1'b0, c_cs_scc );

		// --------------------------------------------------------------------
		//	Idle bus: no chip select must ever be asserted
		// --------------------------------------------------------------------
		bus_valid	= 1'b0;
		#1;
		check( "idle bus (no cs)", chip_selects == c_cs_none );
		check( "idle bus (bus_ready==0)", bus_ready == 1'b0 );

		repeat( 10 ) @( posedge clk );

		if( error_count == 0 ) begin
			$display( "OK   : all tests passed" );
		end
		else begin
			$fatal( 1, "%0d test(s) failed", error_count );
		end
		$finish;
	end
endmodule

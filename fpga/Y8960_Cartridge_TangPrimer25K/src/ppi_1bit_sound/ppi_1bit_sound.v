//
//	ppi_1bit_sound.v
//	 MSX 1bit sound port (PPI port C bit7, write only)
//
//	Copyright (C) 2026 Takayuki Hara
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

//	The MSX main unit PPI (I/O AAh/ABh) owns the read side, so this module
//	never answers a read to avoid a bus conflict. Only writes are snooped.
//	  AAh write                : 1bit sound = bus_wdata[7]
//	  ABh write 0xxx_111xb     : bit set/reset of port C bit7 (0Eh: 0, 0Fh: 1)
//	  ABh write 1xxx_xxxxb     : mode set, port C bit7 = 0
//
//	The I2S output takes one mixer sample every 10.6usec (94.38kHz, about
//	455 clocks), without averaging. A shorter high pulse, such as the key
//	click in R800 mode, can fall between two samples and be lost. So a high
//	pulse is kept for at least c_min_high_width clocks (about 11.9usec).
//	Longer pulses are not changed.
module ppi_1bit_sound (
	input			clk,
	input			reset_n,
	input			bus_cs,
	input			bus_address,		//	0:AAh, 1:ABh
	input			bus_write,
	input			bus_valid,
	output			bus_ready,
	input	[7:0]	bus_wdata,
	output			sound_out
);
	localparam		c_min_high_width = 512;

	reg				ff_sound = 1'b0;
	reg				ff_sound_d = 1'b0;
	reg		[8:0]	ff_high_count = 9'd0;
	wire			w_bus_write = bus_cs & bus_valid & bus_write;

	always @( posedge clk ) begin
		if( !reset_n ) begin
			ff_sound <= 1'b0;
		end
		else if( w_bus_write ) begin
			if( !bus_address ) begin
				ff_sound <= bus_wdata[7];
			end
			else if( bus_wdata[7] ) begin
				//	8255 mode set clears all output latches.
				ff_sound <= 1'b0;
			end
			else if( bus_wdata[3:1] == 3'd7 ) begin
				ff_sound <= bus_wdata[0];
			end
		end
	end

	//	ff_sound itself is high on the rising edge clock, and ff_high_count
	//	keeps the output high for the remaining c_min_high_width - 1 clocks.
	always @( posedge clk ) begin
		if( !reset_n ) begin
			ff_sound_d		<= 1'b0;
			ff_high_count	<= 9'd0;
		end
		else begin
			ff_sound_d		<= ff_sound;
			if( ff_sound && !ff_sound_d ) begin
				ff_high_count	<= c_min_high_width - 1;
			end
			else if( ff_high_count != 9'd0 ) begin
				ff_high_count	<= ff_high_count - 9'd1;
			end
		end
	end

	assign bus_ready	= 1'b1;
	assign sound_out	= ff_sound | (ff_high_count != 9'd0);
endmodule

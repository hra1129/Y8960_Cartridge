//
// tr_pcm.v
//	 turboR PCM Device
//	 Revision 1.00
//
// Copyright (c) 2019 Takayuki Hara
// All rights reserved.
//
// Redistribution and use of this source code or any derivative works, are
// permitted provided that the following conditions are met:
//
// 1. Redistributions of source code must retain the above copyright notice,
//	  this list of conditions and the following disclaimer.
// 2. Redistributions in binary form must reproduce the above copyright
//	  notice, this list of conditions and the following disclaimer in the
//	  documentation and/or other materials provided with the distribution.
// 3. Redistributions may not be sold, nor may they be used in a commercial
//	  product or activity without specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
// "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED
// TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR
// PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR
// CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO,
// PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS;
// OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY,
// WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR
// OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF
// ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// ----------------------------------------------------------------------------
//	Update history
// ----------------------------------------------------------------------------
//	20th, July, 2022
//		Bugfix. Remove NON blocking load by t.hara.
//
//	22nd, March, 2021
//		Modified by KdL
//		PreScaler with lfsr counter.
//
//	04th, December, 2019
//		Modified by t.hara
//		Initial value of ff_da0 and ff_da1 changed to 127 (level=0).
//
//	30th, November, 2019
//		First release by t.hara
//		But not implemented a digital filter (LPF) yet.
// ----------------------------------------------------------------------------
//

module tr_pcm #(
	parameter		BUILTIN = 0
) (
	input			clk,
	input			reset_n,
	input			enable,				//	21.47727MHz clock enable
	input			bus_cs,
	input			bus_io,				//	1: I/O port, 0: memory mapped I/O
	input			bus_address,		//	0: A4h/7FE0h, 1: A5h/7FE1h
	input			bus_write,
	input			bus_valid,
	output			bus_ready,
	input	[ 7:0]	bus_wdata,
	output	[ 7:0]	bus_rdata,
	output			bus_rdata_en,
	input signed [7:0]	sound_in,
	output signed [7:0]	sound_out,
	output			mute_off			//	0: mute the whole Y8960 output
);
	wire			w_bus_write = bus_cs & bus_valid & bus_write;
	wire	[ 7:0]	w_wave_in;
	wire	[ 7:0]	w_wave_out;
	wire	[ 7:0]	w_sample_hold_in;
	wire	[ 7:0]	w_filter_in;
	wire	[ 7:0]	w_filter_out;
	reg		[ 7:0]	ff_sample_hold;
	reg		[ 7:0]	ff_wave_out;
	reg		[10:0]	ff_counter_low;		//	0...1363 (PreScaler by LFSR algorithm)
	wire			w_lfsr_d0;
	wire			w_counter_low_end;
	wire	[ 7:0]	w_active_buffer;
	reg		[ 1:0]	ff_counter;			//	2bit counter (63.5usec)
	reg				ff_adda;			//	ADDA buffer type select	  0: single buffer, 1: double buffer
	reg				ff_mute_off;		//	mute control			  0: mute, 1: active
	reg				ff_filt;			//	sample hold signal select 0: base signal, 1: filter signal
	reg				ff_sel;				//	filter input select		  0: D/A converter output, 1: sound_in
	reg				ff_smpl;			//	sample hold				  0: disable, 1: enable
	reg		[ 7:0]	ff_da0;				//	wave data 1st
	reg		[ 7:0]	ff_da1;				//	wave data 2nd

	//--------------------------------------------------------------
	// latch
	//--------------------------------------------------------------
	always @( posedge clk ) begin
		if( !reset_n ) begin
			ff_da0 <= 8'd127;
		end
		else if( w_bus_write && !bus_address ) begin
			ff_da0 <= bus_wdata;
		end
		else begin
			//	hold
		end
	end

	always @( posedge clk ) begin
		if( !reset_n ) begin
			ff_da1 <= 8'd127;
		end
		else if( enable && w_counter_low_end ) begin
			ff_da1 <= ff_da0;
		end
		else begin
			//	hold
		end
	end

	assign w_active_buffer	= (ff_adda == 1'b1) ? ff_da1 : ff_da0;

	//--------------------------------------------------------------
	// base counter
	//--------------------------------------------------------------
	xnor(w_lfsr_d0,ff_counter_low[10],ff_counter_low[8]);
	assign w_counter_low_end = (ff_counter_low == 11'd67);	// LFSR count = 1364 clock ticks

	always @( posedge clk ) begin
		if( !reset_n ) begin
			ff_counter_low <= 11'd0;
		end
		else if( enable ) begin
			ff_counter_low <= w_counter_low_end ? 11'd0 : {ff_counter_low[9:0],w_lfsr_d0};
		end
	end

	always @( posedge clk ) begin
		if( !reset_n ) begin
			ff_counter <= 2'd0;
		end
		else begin
			//	A write to A4h restarts the counter; the prescaler phase is kept.
			if( w_bus_write && !bus_address ) begin
				ff_counter <= 2'd0;
			end
			else if( enable && w_counter_low_end ) begin
				ff_counter <= ff_counter + 2'd1;
			end
			else begin
				//	hold
			end
		end
	end

	//--------------------------------------------------------------
	// sample hold
	//--------------------------------------------------------------
	always @( posedge clk ) begin
		if( !reset_n ) begin
			ff_smpl <= 1'b0;
		end
		else begin
			if( w_bus_write && bus_address ) begin
				ff_smpl <= bus_wdata[4];
			end
			else begin
				//	hold
			end
		end
	end

	always @( posedge clk ) begin
		if( !reset_n ) begin
			ff_sample_hold <= 8'd0;
		end
		else begin
			if( enable && !ff_smpl ) begin
				ff_sample_hold <= w_sample_hold_in;
			end
			else begin
				//	hold
			end
		end
	end

	assign w_sample_hold_in = ( ff_filt ) ? ff_wave_out : w_filter_out;
	assign w_wave_in		= 8'd127 - sound_in;

	//--------------------------------------------------------------
	// selector
	//--------------------------------------------------------------
	always @( posedge clk ) begin
		if( !reset_n ) begin
			ff_sel <= 1'b0;
		end
		else begin
			if( w_bus_write && bus_address ) begin
				ff_sel <= bus_wdata[3];
			end
			else begin
				//	hold
			end
		end
	end

	always @( posedge clk ) begin
		if( !reset_n ) begin
			ff_filt <= 1'b0;
		end
		else begin
			if( w_bus_write && bus_address ) begin
				ff_filt <= bus_wdata[2];
			end
			else begin
				//	hold
			end
		end
	end

	always @( posedge clk ) begin
		if( !reset_n ) begin
			ff_mute_off <= 1'b0;
		end
		else begin
			if( w_bus_write && bus_address ) begin
				ff_mute_off <= bus_wdata[1];
			end
			else begin
				//	hold
			end
		end
	end

	always @( posedge clk ) begin
		if( !reset_n ) begin
			ff_adda <= 1'b0;
		end
		else begin
			if( w_bus_write && bus_address ) begin
				ff_adda <= bus_wdata[0];
			end
			else begin
				//	hold
			end
		end
	end

	//--------------------------------------------------------------
	// digital filter (T.B.D.: currently through)
	//--------------------------------------------------------------
	assign w_filter_in	= ( ff_sel == 1'b0 ) ? ff_wave_out : w_wave_in;
	assign w_filter_out = w_filter_in;

	//--------------------------------------------------------------
	// PCM register read
	//--------------------------------------------------------------
	wire w_comp = (w_active_buffer > ff_sample_hold) ? 1'b0 : 1'b1;
	reg [7:0] ff_rdata = 8'hFF;
	reg ff_rdata_en = 1'b0;

	always @( posedge clk ) begin
		if( !reset_n ) begin
			ff_rdata <= 8'hFF;
			ff_rdata_en <= 1'b0;
		end
		else if( bus_cs && bus_valid && !bus_write && (BUILTIN || !bus_io) ) begin
			ff_rdata <= bus_address ?
				{ w_comp, 2'd0, ff_smpl, ff_sel, ff_filt, ff_mute_off, ff_adda } :
				{ 6'd0, ff_counter };
			ff_rdata_en <= 1'b1;
		end
		else begin
			ff_rdata <= 8'hFF;
			ff_rdata_en <= 1'b0;
		end
	end

	assign bus_rdata = ff_rdata;
	assign bus_rdata_en = ff_rdata_en;

	//--------------------------------------------------------------
	// PCM data output
	//--------------------------------------------------------------
	assign w_wave_out	= 8'd127 - w_active_buffer;

	always @( posedge clk ) begin
		if( !reset_n ) begin
			ff_wave_out <= 8'd0;
		end
		else if( enable ) begin
			ff_wave_out <= w_wave_out;
		end
	end

	assign sound_out	= (ff_mute_off == 1'b0 ) ? 8'd0 : w_filter_out;
	assign mute_off		= ff_mute_off;
	assign bus_ready	= 1'b1;
endmodule

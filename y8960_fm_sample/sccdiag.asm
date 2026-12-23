; -----------------------------------------------------------------------------
;   SCCDIAG [Y8960 SCC diagnostic]
;
;   1. Writes a sawtooth to the wave RAM of SCC ch.A and reads it back.
;   2. Plays ch.A (about 440Hz, volume 15) for about 3 seconds.
;   3. Prints the read back data.
;
;   Build:
;       zma sccdiag.asm SCCDIAG.COM
; -----------------------------------------------------------------------------

BDOS			:= 0x0005
_TERM0			:= 0x00
_CONOUT			:= 0x02
RDSLT			:= 0x000C
WRSLT			:= 0x0014
ENASLT			:= 0x0024
RAMAD1			:= 0xF342
RAMAD2			:= 0xF343
EXPTBL			:= 0xFCC1
SCC_MODE		:= 0x4FFB		; bit0: RAM Mode
PCM_CONTROL		:= 0x7FE1		; turboR PCM A5h (MMIO)
PCM_MUTE_OFF	:= 0x02			; bit1 = 0 mutes the whole Y8960 output
VDP_STATUS		:= 0x99

SC_ENABLER		:= 0x40
SC_DEVSEL		:= 0x41
SC_ENABLE_KEY	:= 0x80
SC_ENABLED		:= 0x7F
SC_DEVICE_ID	:= 0x02
SC_DEVICE_ACK	:= 0xFD

EN2_OPL2		:= 0x01
EN2_OPM			:= 0x04
OPL_ADDR		:= 0xC0

MIXER_SCC		:= 0x7FFA
SCC_BANK2		:= 0x9000
SCC_BANK2_RM	:= 0x4FFE
SCC_WAVE		:= 0x9800
SCC_FREQ		:= 0x9880
SCC_VOLUME		:= 0x988A
SCC_ENABLE		:= 0x988F

PLAY_FRAMES		:= 180

			org		0x100
			scope	entry_point
entry_point::
			ld		de, title_message
			call	puts

			call	sc_detect
			ld		de, not_detected_message
			jp		c, puts_and_exit

			call	find_slot
			ld		de, slot_error_message
			jp		c, puts_and_exit

			ld		de, playing_message
			call	puts

			di
			call	map_cartridge

			ld		hl, MIXER_SCC
			ld		[hl], 0x80

			ld		hl, SCC_BANK2_RM	; RAM Mode=1 (left by the Y8960 BIOS)
			ld		[hl], 0x3F
			ld		hl, SCC_BANK2		; RAM Mode=0
			ld		[hl], 0x3F

			ld		hl, SCC_WAVE
			ld		a, 0x80
			ld		b, 32
wave_loop:
			ld		[hl], a
			inc		hl
			add		a, 8
			djnz	wave_loop

			ld		hl, SCC_WAVE
			ld		de, readback
			ld		bc, 32
			ldir

			ld		hl, SCC_FREQ
			ld		[hl], 0xFD
			inc		hl
			ld		[hl], 0x00
			ld		hl, SCC_VOLUME
			ld		[hl], 0x0F
			ld		hl, SCC_ENABLE
			ld		[hl], 0x01

			ld		b, PLAY_FRAMES
play_loop:
			call	wait_vsync
			djnz	play_loop

			ld		hl, SCC_VOLUME
			ld		[hl], 0x00
			ld		hl, SCC_ENABLE
			ld		[hl], 0x00
			ld		hl, SCC_BANK2
			ld		[hl], 0x02
			ld		hl, SCC_BANK2_RM
			ld		[hl], 0x02

			call	unmap_cartridge
			ei

			ld		de, readback_message
			call	puts
			ld		hl, readback
			ld		c, 0				; C = number of errors
			ld		a, 0x80
			ld		[expect], a
			ld		b, 32
dump_loop:
			ld		a, [expect]
			cp		a, [hl]
			jr		z, match
			inc		c
match:
			add		a, 8
			ld		[expect], a
			ld		a, [hl]
			push	bc
			push	hl
			call	puthex
			ld		a, ' '
			call	putc
			pop		hl
			pop		bc
			ld		a, b
			and		a, 0x07
			cp		a, 1
			jr		nz, no_crlf
			push	bc
			push	hl
			ld		de, crlf_message
			call	puts
			pop		hl
			pop		bc
no_crlf:
			inc		hl
			djnz	dump_loop

			ld		a, c
			or		a, a
			ld		de, ok_message
			jp		z, puts_and_exit
			ld		de, ng_message
			jp		puts_and_exit
			endscope

			scope	puts_and_exit
puts_and_exit::
			push	de
			call	restore_en2			; before the BDOS calls (CTRL+C)
			pop		de
			call	puts
			ld		c, _TERM0
			jp		BDOS
			endscope

; -----------------------------------------------------------------------------
; restore_en2: restores 7FFFh (I/O Enabler2) of the cartridge to the value
;   before the start, so that the next run (and other software) sees the
;   original state.
; -----------------------------------------------------------------------------
			scope	restore_en2
restore_en2::
			ld		a, [en2_changed]
			or		a, a
			ret		z
			xor		a, a
			ld		[en2_changed], a
			ld		a, [saved_en2]
			ld		e, a
			ld		a, [cur_slot]
			ld		hl, 0x7FFF
			call	WRSLT
			ei
			ret
			endscope

; -----------------------------------------------------------------------------
; sc_detect: Cf = 1 if the System Controller is not detected
; -----------------------------------------------------------------------------
			scope	sc_detect
sc_detect::
			in		a, [SC_ENABLER]		; saves the current state (40h/41h
			cpl							; return ~ID of the selected device)
			ld		[saved_sc_enabler], a
			in		a, [SC_DEVSEL]
			cpl
			ld		[saved_sc_devsel], a
			ld		a, SC_ENABLE_KEY
			out		[SC_ENABLER], a
			in		a, [SC_ENABLER]
			cp		a, SC_ENABLED
			jr		nz, not_detected
			ld		a, SC_DEVICE_ID
			out		[SC_DEVSEL], a
			in		a, [SC_DEVSEL]
			cp		a, SC_DEVICE_ACK
			jr		nz, not_detected
			call	sc_restore
			or		a, a
			ret
not_detected:
			call	sc_restore
			scf
			ret

sc_restore:
			ld		a, [saved_sc_enabler]
			out		[SC_ENABLER], a
			cp		a, SC_ENABLE_KEY
			ret		nz
			ld		a, [saved_sc_devsel]
			out		[SC_DEVSEL], a
			ret
			endscope

; -----------------------------------------------------------------------------
; find_slot: same search as CANCAN. cur_slot = slot of the cartridge.
; output: Cf = 1 if not found
; -----------------------------------------------------------------------------
			scope	find_slot
find_slot::
			ld		b, 0
prim_loop:
			ld		hl, EXPTBL
			ld		c, b
			ld		b, 0
			add		hl, bc
			ld		b, c
			ld		a, [hl]
			and		a, 0x80
			jr		nz, expanded
			ld		a, b
			ld		[cur_slot], a
			push	bc
			call	try_slot
			pop		bc
			ret		nc
			jr		next_prim
expanded:
			ld		c, 0
sub_loop:
			ld		a, c
			rlca
			rlca
			and		a, 0x0C
			or		a, b
			or		a, 0x80
			ld		[cur_slot], a
			push	bc
			call	try_slot
			pop		bc
			ret		nc
			inc		c
			ld		a, c
			cp		a, 4
			jr		nz, sub_loop
next_prim:
			inc		b
			ld		a, b
			cp		a, 4
			jr		nz, prim_loop
			scf
			ret

try_slot:
			ld		a, [cur_slot]
			ld		hl, 0x4000
			call	RDSLT
			cp		a, 'A'
			scf
			ret		nz
			ld		a, [cur_slot]
			ld		hl, 0x4001
			call	RDSLT
			cp		a, 'B'
			scf
			ret		nz
			call	bios_ram_mode_off		; Expose 7FFFh before reading Enabler2.
			ld		a, [cur_slot]
			ld		hl, 0x7FFF
			call	RDSLT
			ld		[saved_en2], a
			bit		4, a				; Slot detection uses C0h; leave C2h/C3h selected.
			scf
			ret		nz
			; Reserved bits 6, 5 and 3 of 7FFFh read 0.
			; Neither ROM nor RAM behaves like this, and the result does not
			; depend on the state left by a previous run.
			ld		e, 0x68
			call	write_read_en2
			jr		nz, restore_fail
			ld		e, 0x68 | EN2_OPL2 | EN2_OPM
			call	write_read_en2
			cp		a, EN2_OPL2 | EN2_OPM
			jr		nz, restore_fail
			in		a, [OPL_ADDR]
			and		a, 0x07
			cp		a, 0x06
			jr		nz, restore_fail
			ld		a, [saved_en2]		; keeps the other enable bits
			and		a, 0x87
			or		a, EN2_OPL2 | EN2_OPM
			ld		e, a
			ld		a, [cur_slot]
			ld		hl, 0x7FFF
			call	WRSLT
			call	pcm_unmute
			ld		a, 1
			ld		[en2_changed], a
			or		a, a
			ret
restore_fail:
			ld		a, [saved_en2]
			ld		e, a
			ld		a, [cur_slot]
			ld		hl, 0x7FFF
			call	WRSLT
			scf
			ret

; write_read_en2: writes E to 7FFFh of cur_slot, A = read back value, Zf = (A == 0)
write_read_en2:
			ld		a, [cur_slot]
			ld		hl, 0x7FFF
			call	WRSLT
			ld		a, [cur_slot]
			ld		hl, 0x7FFF
			call	RDSLT
			or		a, a
			ret
			endscope

; -----------------------------------------------------------------------------
; pcm_unmute: sets MUTE (bit1) of the turboR PCM control (7FE1h) of cur_slot.
;   MUTE = 0 after reset mutes the whole Y8960 output. Bits 0, 2-4 are kept.
; -----------------------------------------------------------------------------
			scope	pcm_unmute
pcm_unmute::
			ld		a, [cur_slot]
			ld		hl, PCM_CONTROL
			call	RDSLT
			and		a, 0x1F
			or		a, PCM_MUTE_OFF
			ld		e, a
			ld		a, [cur_slot]
			ld		hl, PCM_CONTROL
			call	WRSLT
			ei
			ret
			endscope

; -----------------------------------------------------------------------------
; bios_ram_mode_off (same as CANCAN): if the Y8960 BIOS ("MSSE8960" at 4010h)
;   is found in cur_slot, writes RAM Mode=0 (4FFBh=00h) once.
;   The BIOS can leave RAM Mode=1 at DOS startup. A RAM bank in BANK1 then
;   hides Enabler2 at 7FFFh. The BIOS re-enables RAM Mode before changing banks.
; -----------------------------------------------------------------------------
			scope	bios_ram_mode_off
bios_ram_mode_off::
			ld		hl, 0x4010
			ld		de, bios_signature
			ld		b, 8
sig_loop:
			push	bc
			push	de
			ld		a, [cur_slot]
			call	RDSLT
			pop		de
			pop		bc
			ex		de, hl
			cp		a, [hl]
			ex		de, hl
			ret		nz
			inc		hl
			inc		de
			djnz	sig_loop
			ld		a, [cur_slot]
			ld		hl, SCC_MODE
			ld		e, 0x00
			call	WRSLT
			ei
			ret
			endscope

bios_signature:
			ds		"MSSE8960"

			scope	map_cartridge
map_cartridge::
			ld		a, [cur_slot]
			ld		h, 0x40
			call	ENASLT
			ld		a, [cur_slot]
			ld		h, 0x80
			jp		ENASLT
			endscope

			scope	unmap_cartridge
unmap_cartridge::
			ld		a, [RAMAD1]
			ld		h, 0x40
			call	ENASLT
			ld		a, [RAMAD2]
			ld		h, 0x80
			jp		ENASLT
			endscope

			scope	wait_vsync
wait_vsync::
			in		a, [VDP_STATUS]
			rlca
			jr		nc, wait_vsync
			ret
			endscope

			scope	puthex
puthex::
			push	af
			rrca
			rrca
			rrca
			rrca
			call	nibble
			pop		af
nibble:
			and		a, 0x0F
			add		a, '0'
			cp		a, '9' + 1
			jr		c, putc
			add		a, 'A' - '0' - 10
			jr		putc
			endscope

			scope	puts
puts::
			ld		a, [de]
			or		a, a
			ret		z
			inc		de
			push	de
			call	putc
			pop		de
			jr		puts
			endscope

			scope	putc
putc::
			ld		e, a
			ld		c, _CONOUT
			jp		BDOS
			endscope

title_message:
			ds		"SCCDIAG [Y8960 SCC diagnostic]\r\n"
			db		0
not_detected_message:
			ds		"Y8960 is not detected.\r\n"
			db		0
slot_error_message:
			ds		"Cartridge slot is not found.\r\n"
			db		0
playing_message:
			ds		"Playing SCC ch.A 440Hz (3 sec)...\r\n"
			db		0
readback_message:
			ds		"Wave RAM read back (expect 80 88 90 ... F8 00 08 ... 78):\r\n"
			db		0
crlf_message:
			ds		"\r\n"
			db		0
ok_message:
			ds		"Wave RAM: OK\r\n"
			db		0
ng_message:
			ds		"Wave RAM: NG\r\n"
			db		0
cur_slot:
			db		0
saved_en2:
			db		0
en2_changed:
			db		0
saved_sc_enabler:
			db		0
saved_sc_devsel:
			db		0
expect:
			db		0
readback:
			space	32

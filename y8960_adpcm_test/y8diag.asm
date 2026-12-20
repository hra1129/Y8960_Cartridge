; -----------------------------------------------------------------------------
;   Y8DIAG: CANCAN find_and_enable diagnostic (SLOT#2)
;   zma y8diag.asm Y8DIAG.COM
; -----------------------------------------------------------------------------
BDOS			:= 0x0005
_TERM0			:= 0x00
_CONOUT			:= 0x02
RDSLT			:= 0x000C
WRSLT			:= 0x0014
EXPTBL			:= 0xFCC1
OPL_ADDR		:= 0xC0

			org		0x100
entry_point::
			ld		de, msg_exptbl
			call	puts
			ld		a, [EXPTBL + 2]
			call	put_hex_sp
			ld		a, [EXPTBL + 2]
			and		a, 0x80
			or		a, 2
			ld		[cur_slot], a
			ld		de, msg_slot
			call	puts
			ld		a, [cur_slot]
			call	put_hex_sp
			call	crlf

			ld		de, msg_4000
			call	puts
			ld		hl, 0x4000
			ld		b, 4
			call	dump_bytes
			ld		de, msg_4010
			call	puts
			ld		hl, 0x4010
			ld		b, 8
			call	dump_bytes

			ld		de, msg_4000x8
			call	puts
			ld		b, 8
rep_loop:
			push	bc
			ld		a, [cur_slot]
			ld		hl, 0x4000
			call	RDSLT
			ei
			call	put_hex_sp
			pop		bc
			djnz	rep_loop
			call	crlf

			ld		de, msg_7fff
			call	puts
			call	read_7fff
			ld		[saved_en2], a
			call	put_hex_sp
			call	crlf

			ld		de, msg_w68
			call	puts
			ld		e, 0x68
			call	write_7fff
			call	read_7fff
			call	put_hex_sp
			call	crlf

			ld		de, msg_w6d
			call	puts
			ld		e, 0x6D
			call	write_7fff
			call	read_7fff
			call	put_hex_sp
			call	crlf

			ld		de, msg_inc0
			call	puts
			in		a, [OPL_ADDR]
			call	put_hex_sp
			in		a, [OPL_ADDR]
			call	put_hex_sp
			call	crlf

			ld		a, [saved_en2]
			ld		e, a
			call	write_7fff
			ld		de, msg_restore
			call	puts
			call	read_7fff
			call	put_hex_sp
			call	crlf

			ld		c, _TERM0
			jp		BDOS

; HL = address, B = count
dump_bytes:
			push	bc
			push	hl
			ld		a, [cur_slot]
			call	RDSLT
			ei
			call	put_hex_sp
			pop		hl
			pop		bc
			inc		hl
			djnz	dump_bytes
			jp		crlf

read_7fff:
			ld		a, [cur_slot]
			ld		hl, 0x7FFF
			call	RDSLT
			ei
			ret

; E = data
write_7fff:
			ld		a, [cur_slot]
			ld		hl, 0x7FFF
			call	WRSLT
			ei
			ret

put_hex_sp:
			push	af
			rrca
			rrca
			rrca
			rrca
			call	put_nibble
			pop		af
			call	put_nibble
			ld		a, ' '
			jp		putc

put_nibble:
			and		a, 0x0F
			add		a, '0'
			cp		a, '9' + 1
			jr		c, put_nibble_out
			add		a, 'A' - '9' - 1
put_nibble_out:
			jp		putc

crlf:
			ld		a, 0x0D
			call	putc
			ld		a, 0x0A
			jp		putc

puts:
			ld		a, [de]
			or		a, a
			ret		z
			inc		de
			push	de
			call	putc
			pop		de
			jr		puts

putc:
			ld		e, a
			ld		c, _CONOUT
			jp		BDOS

msg_exptbl:
			ds		"Y8DIAG (SLOT#2)\r\nEXPTBL+2: "
			db		0
msg_slot:
			ds		" slot: "
			db		0
msg_4000:
			ds		"4000h-4003h: "
			db		0
msg_4010:
			ds		"4010h-4017h: "
			db		0
msg_4000x8:
			ds		"4000h x8   : "
			db		0
msg_7fff:
			ds		"7FFFh      : "
			db		0
msg_w68:
			ds		"W68->7FFFh : "
			db		0
msg_w6d:
			ds		"W6D->7FFFh : "
			db		0
msg_inc0:
			ds		"IN C0h x2  : "
			db		0
msg_restore:
			ds		"restore    : "
			db		0
cur_slot:
			db		0
saved_en2:
			db		0

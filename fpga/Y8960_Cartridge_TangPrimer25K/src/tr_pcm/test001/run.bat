@echo off
if not exist work vlib work
vlog ..\tr_pcm.v
if errorlevel 1 exit /b 1
vlog -sv tb.sv
if errorlevel 1 exit /b 1
vsim -c -t 1ps -do run.do tb
if errorlevel 1 exit /b 1
move /Y transcript log.txt

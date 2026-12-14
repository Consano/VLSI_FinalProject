@echo off
REM Compiles and runs the testbench, output to console and tb_log.txt
REM Usage: run.bat [+N=20000] [+SEED=1]
iverilog -g2012 -o tb.vvp tb_tx.v tx_top.v enc_8b10b.v enc_5b6b.v enc_3b4b.v serializer.v dec_8b10b.v
if errorlevel 1 exit /b 1
vvp -n tb.vvp %* > tb_log.txt
set RC=%errorlevel%
type tb_log.txt
if not "%RC%"=="0" echo *** TESTBENCH FAILED (exit %RC%) ***
exit /b %RC%

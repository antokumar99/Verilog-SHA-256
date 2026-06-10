@echo off
REM ===========================================================================
REM  build.bat -- one-command Vivado build for the hash8 project (Windows)
REM
REM  Usage, from the repository root:
REM      scripts\build.bat            full build: synth + impl + bitstream
REM      scripts\build.bat sim        run the self-checking testbench only
REM      scripts\build.bat program    program the Basys 3 with the bitstream
REM
REM  Requires vivado.bat to be on PATH.  If it is not, run the Vivado settings
REM  script first, for example:
REM      C:\Xilinx\Vivado\2023.1\settings64.bat
REM ===========================================================================

setlocal

where vivado >nul 2>nul
if errorlevel 1 (
    echo.
    echo ERROR: vivado is not on PATH.
    echo Run your Vivado settings64.bat first, e.g.
    echo     C:\Xilinx\Vivado\2023.1\settings64.bat
    echo.
    exit /b 1
)

set "SCRIPT_DIR=%~dp0"

if /i "%~1"=="sim" (
    echo Running simulation...
    vivado -mode batch -notrace -source "%SCRIPT_DIR%run_sim.tcl"
    goto :done
)

if /i "%~1"=="program" (
    echo Programming board...
    vivado -mode batch -notrace -source "%SCRIPT_DIR%program_board.tcl"
    goto :done
)

echo Running full build: synthesis, implementation, bitstream...
vivado -mode batch -notrace -source "%SCRIPT_DIR%create_project.tcl"

:done
if errorlevel 1 (
    echo.
    echo BUILD FAILED -- see vivado.log
    exit /b 1
)

echo.
echo OK
endlocal

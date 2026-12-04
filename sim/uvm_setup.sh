export QUESTA_ROOT=/home/cad/eda/MENTORGRAPHICS/Questasim/questasim

export UVM_SRC="$QUESTA_ROOT/verilog_src/uvm-1.1d/src"

export UVM_LIB=mtiUvm

if [ -f "$UVM_SRC/uvm_macros.svh" ]; then
    echo "UVM 1.1d environment configured"
    echo "UVM library: $UVM_LIB"
    echo "UVM headers: $UVM_SRC"
else
    echo "ERROR: UVM headers not found"
    return 1
fi

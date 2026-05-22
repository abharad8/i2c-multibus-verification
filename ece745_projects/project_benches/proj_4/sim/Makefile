export ECE745_PROJECT_HOME ?= $(PWD)/../../..

include $(ECE745_PROJECT_HOME)/verification_ip/interface_packages/wb_pkg/Makefile
include $(ECE745_PROJECT_HOME)/verification_ip/interface_packages/i2c_pkg/Makefile
include $(ECE745_PROJECT_HOME)/verification_ip/interface_packages/ncsu_pkg/Makefile
include $(ECE745_PROJECT_HOME)/verification_ip/environment_packages/i2cmb_env_pkg/Makefile


TEST_NAME ?= test_main
SEED      ?= 100
UCDB      ?= $(TEST_NAME)_$(SEED).ucdb

clean:
	rm -rf work *.wlf transcript qrun.out *.ucdb *.vstf

comp_I2C_MB:
	vcom -cover bsf ../rtl/iicmb_int_pkg.vhd
	vcom -cover bsf ../rtl/iicmb_pkg.vhd
	vcom -cover bsf ../rtl/mbyte.vhd
	vcom -cover bsf ../rtl/mbit.vhd
	vcom -cover bsf ../rtl/bus_state.vhd
	vcom -cover bsf ../rtl/filter.vhd
	vcom -cover bsf ../rtl/conditioner.vhd
	vcom -cover bsf ../rtl/conditioner_mux.vhd
	vcom -cover bsf ../rtl/iicmb_m.vhd
	vcom -cover bsf ../rtl/regblock.vhd
	vcom -cover bsf ../rtl/wishbone.vhd
	vcom -cover bsf ../rtl/iicmb_m_wb.vhd

comp_bench: comp_ncsu_pkg comp_wb_pkg comp_i2c_pkg comp_i2cmb_env_pkg
	vlog ../testbench/top.sv

optimize:
	vopt +acc top -o optimized_debug_top_tb

compile: comp_I2C_MB comp_bench optimize

debug:
	qrun -64 -gui -visualizer -onfinish stop -classdebug -uvmcontrol=all -msgmode both -permit_unmatched_virtual_intf -l run.log -f lab1_filelist.f -sv_seed 123456 -msglimit error -msglimitcount 20 -do "set IterationLimit 140000; set NoQuitOnFinish 1; coverage attribute -name TESTNAME -value test_top; coverage save -onexit test_top.ucdb; do wave.do" -debug,livesim -qwavedb=+signal+memory=1024+report+parameter+class+assertion+uvm_schematic+msg+classmemory=1024+statictaskfunc -top top -covermultiuserenv -designfile design.bin 


simulate_batch:
	vsim -c -classdebug -coverage -msgmode both \
	     -sv_seed $(SEED) +TEST_NAME=$(TEST_NAME) \
	     -do "coverage attribute -name TESTNAME -value $(TEST_NAME); \
	          coverage save -onexit $(UCDB); run -all; quit" \
	     optimized_debug_top_tb


simulate:
	vsim -i -classdebug -msgmode both \
	     -sv_seed $(SEED) +TEST_NAME=$(TEST_NAME) \
	     -do "set NoQuitOnFinish 1; do wave.do" \
	     optimized_debug_top_tb


regress:
	bash regress.sh


run_single: clean compile simulate_batch

merge_coverage:
	xml2ucdb -format Excel ./i2cmb_test_plan.xml ./test_plan.ucdb
	vcover merge -stats=none merged_tests.ucdb *.ucdb
	vcover merge -stats=none regression.ucdb merged_tests.ucdb test_plan.ucdb

view_coverage:
	vsim -viewcov ./regression.ucdb

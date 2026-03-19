onerror {quit -code 1}
source "D:/UCIe/UCIe_protocol_layer/vunit_out/test_output/lib.tb_pcie_engine.test_tlp_to_flit_22a4a9a94caa59f38769944efe47d7dfdeefe1de/modelsim/common.do"
set failed [vunit_load]
if {$failed} {quit -code 1}
set failed [vunit_run]
if {$failed} {quit -code 1}
quit -code 0

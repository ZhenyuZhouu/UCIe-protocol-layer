onerror {quit -code 1}
source "D:/UCIe/UCIe_protocol_layer/vunit_out/test_output/lib.tb_pcie_engine.test_flit_to_tlp_8d4a5f00958d854e1363dbaa3041778dc0b51bc1/modelsim/common.do"
set failed [vunit_load]
if {$failed} {quit -code 1}
set failed [vunit_run]
if {$failed} {quit -code 1}
quit -code 0

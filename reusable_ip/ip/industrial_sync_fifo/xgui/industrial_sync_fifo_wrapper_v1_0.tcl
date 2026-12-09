# Definitional proc to organize widgets for parameters.
proc init_gui { IPINST } {
  ipgui::add_param $IPINST -name "Component_Name"
  #Adding Page
  set Page_0 [ipgui::add_page $IPINST -name "Page 0"]
  ipgui::add_param $IPINST -name "ALMOST_EMPTY_LEVEL" -parent ${Page_0}
  ipgui::add_param $IPINST -name "ALMOST_FULL_LEVEL" -parent ${Page_0}
  ipgui::add_param $IPINST -name "COUNT_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "DATA_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "DEPTH" -parent ${Page_0}


}

proc update_PARAM_VALUE.ALMOST_EMPTY_LEVEL { PARAM_VALUE.ALMOST_EMPTY_LEVEL } {
	# Procedure called to update ALMOST_EMPTY_LEVEL when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.ALMOST_EMPTY_LEVEL { PARAM_VALUE.ALMOST_EMPTY_LEVEL } {
	# Procedure called to validate ALMOST_EMPTY_LEVEL
	return true
}

proc update_PARAM_VALUE.ALMOST_FULL_LEVEL { PARAM_VALUE.ALMOST_FULL_LEVEL } {
	# Procedure called to update ALMOST_FULL_LEVEL when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.ALMOST_FULL_LEVEL { PARAM_VALUE.ALMOST_FULL_LEVEL } {
	# Procedure called to validate ALMOST_FULL_LEVEL
	return true
}

proc update_PARAM_VALUE.COUNT_WIDTH { PARAM_VALUE.COUNT_WIDTH } {
	# Procedure called to update COUNT_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.COUNT_WIDTH { PARAM_VALUE.COUNT_WIDTH } {
	# Procedure called to validate COUNT_WIDTH
	return true
}

proc update_PARAM_VALUE.DATA_WIDTH { PARAM_VALUE.DATA_WIDTH } {
	# Procedure called to update DATA_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.DATA_WIDTH { PARAM_VALUE.DATA_WIDTH } {
	# Procedure called to validate DATA_WIDTH
	return true
}

proc update_PARAM_VALUE.DEPTH { PARAM_VALUE.DEPTH } {
	# Procedure called to update DEPTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.DEPTH { PARAM_VALUE.DEPTH } {
	# Procedure called to validate DEPTH
	return true
}


proc update_MODELPARAM_VALUE.DATA_WIDTH { MODELPARAM_VALUE.DATA_WIDTH PARAM_VALUE.DATA_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.DATA_WIDTH}] ${MODELPARAM_VALUE.DATA_WIDTH}
}

proc update_MODELPARAM_VALUE.DEPTH { MODELPARAM_VALUE.DEPTH PARAM_VALUE.DEPTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.DEPTH}] ${MODELPARAM_VALUE.DEPTH}
}

proc update_MODELPARAM_VALUE.ALMOST_FULL_LEVEL { MODELPARAM_VALUE.ALMOST_FULL_LEVEL PARAM_VALUE.ALMOST_FULL_LEVEL } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.ALMOST_FULL_LEVEL}] ${MODELPARAM_VALUE.ALMOST_FULL_LEVEL}
}

proc update_MODELPARAM_VALUE.ALMOST_EMPTY_LEVEL { MODELPARAM_VALUE.ALMOST_EMPTY_LEVEL PARAM_VALUE.ALMOST_EMPTY_LEVEL } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.ALMOST_EMPTY_LEVEL}] ${MODELPARAM_VALUE.ALMOST_EMPTY_LEVEL}
}

proc update_MODELPARAM_VALUE.COUNT_WIDTH { MODELPARAM_VALUE.COUNT_WIDTH PARAM_VALUE.COUNT_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.COUNT_WIDTH}] ${MODELPARAM_VALUE.COUNT_WIDTH}
}

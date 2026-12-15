create_clock -name board_clk -period 20.000 [get_ports {clk_50mhz}]
create_clock -name soc_clk -period 40.000 [get_nets {clk_soc}]

################################################################################
# nbody.tcl - pravi Vivado projekat i Block Design za drugu fazu projekta
#             (akcelerator za simulaciju N tela na PYNQ ploci)
#
# Pokretanje (u Vivadu, prozor Tcl Console na dnu ekrana, bez otvorenog projekta):
#     cd D:/vlsi/projekat
#     source nbody.tcl
# (u putanji se koriste kose crte /, a ne \)
#
# Ocekivani raspored fajlova:
#     D:/vlsi/projekat/nbody.tcl                  ovaj skript
#     D:/vlsi/projekat/hdl/nbody_pkg.vhd          dati paket
#     D:/vlsi/projekat/hdl/nbody_accel.vhd        vas akcelerator
#     D:/vlsi/projekat/hdl/sqrt.vhd               vas modul za koren
#     D:/vlsi/projekat/hdl/div.vhd                vas modul za deljenje
#     D:/vlsi/projekat/hdl/nbody_bd_wrapper.vhd   dati omotac
#     D:/vlsi/projekat/hdl/*_tb.vhd, body_ram.vhd, RAM_definitions_PK.vhd   (simulacija)
#     D:/vlsi/projekat/hdl/sim_fajlovi/*          (simulacija)
# Svi ostali .vhd fajlovi iz direktorijuma hdl (ako je kod podeljen u vise
# fajlova) dodaju se kao izvorni fajlovi.
#
# Skript pravi projekat D:/vlsi/projekat/nbody_vivado i Block Design "nbody" sa
# procesorskim sistemom, pet AXI BRAM kontrolera sa blok memorijama (x, y, m, ax,
# ay), tri AXI GPIO bloka i omotacem. Imena blokova su ona koja ocekuje notebook
# nbody_pynq.ipynb. Bitstream se generise iz GUI-ja.
################################################################################

# ------------------------------------------------------------------ podesavanja
set project_name nbody_vivado
set fclk_mhz     100        ;# takt programabilne logike (odeljak 5.4 uputstva)
set board_name   ""         ;# npr. "pynq-z2"; prazno = prva pronadjena od poznatih ploca

set dir [file normalize [file dirname [info script]]]
set hdl $dir/hdl

# ------------------------------------------------------------------ provera fajlova
foreach f {nbody_pkg.vhd nbody_accel.vhd nbody_bd_wrapper.vhd} {
    if {![file exists $hdl/$f]} {
        error "Nedostaje fajl $hdl/$f"
    }
}

set sim_names {body_ram.vhd RAM_definitions_PK.vhd}
set sources {}
set sim_sources {}
foreach f [lsort [glob -nocomplain $hdl/*.vhd]] {
    set name [file tail $f]
    if {[string match -nocase *_tb.vhd $name] || [lsearch -exact $sim_names $name] >= 0} {
        lappend sim_sources $f
    } else {
        lappend sources $f
    }
}

# sadrzaj svih izvornih fajlova, za proveru entiteta
set code ""
foreach f $sources {
    set fh [open $f]
    append code [read $fh] "\n"
    close $fh
}
foreach e {nbody_accel sqrt div} {
    set count [llength [regexp -all -inline -nocase "\\mentity\\s+$e\\s+is\\M" $code]]
    if {$count == 0} {
        error "Ni u jednom fajlu u $hdl nema entiteta $e."
    } elseif {$count > 1} {
        error "Entitet $e je definisan $count puta (u direktorijumu hdl treba da bude samo jedan fajl sa njim)."
    }
}
if {[regexp -nocase "architecture\\s+\\w+\\s+of\\s+nbody_accel\\s+is\\s+begin\\s*(--\[^\n\]*\\s*)*end" $code]} {
    error "Arhitektura akceleratora nbody_accel je prazna: u direktorijum hdl treba staviti vas nbody_accel.vhd."
}
set src_list {}
foreach f $sources { lappend src_list [file tail $f] }
set sim_list {}
foreach f $sim_sources { lappend sim_list [file tail $f] }
puts "Izvorni fajlovi:      $src_list"
puts "Simulacioni fajlovi:  $sim_list"

# ------------------------------------------------------------------ projekat
create_project $project_name $dir/$project_name -part xc7z020clg400-1 -force
set_property target_language VHDL [current_project]

# board fajlovi (ako su instalirani); PYNQ ploce rade i bez njih, jer procesorski
# sistem podesava PYNQ slika pri pokretanju, a overlay menja samo programabilnu logiku
set board ""
set candidates [expr {$board_name ne "" ? [list $board_name] : {pynq-z2 pynq-z1 arty-z7-20}}]
foreach k $candidates {
    set board [lindex [get_board_parts -quiet -latest_file_version *$k*] 0]
    if {$board ne ""} { break }
}
if {$board ne ""} {
    set_property board_part $board [current_project]
    puts "Koristi se ploca $board"
} else {
    puts "Board fajlovi nisu pronadjeni; koristi se samo cip xc7z020clg400-1"
}

add_files -norecurse $sources
if {[llength $sim_sources] > 0} {
    add_files -fileset sim_1 -norecurse $sim_sources
}
set data_files [glob -nocomplain $hdl/sim_fajlovi/*]
if {[llength $data_files] > 0} {
    add_files -fileset sim_1 -norecurse $data_files
}
if {[lsearch -glob $sim_sources *nbody_tb.vhd] >= 0} {
    set_property top nbody_tb [get_filesets sim_1]
}
update_compile_order -fileset sources_1

# ------------------------------------------------------------------ Block Design
create_bd_design nbody

# procesorski sistem: jedan AXI master port i takt za programabilnu logiku
set ps [create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7 ps7]
apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 \
    -config [list make_external "FIXED_IO, DDR" apply_board_preset [expr {$board ne "" ? 1 : 0}] \
                  Master Disable Slave Disable] $ps
set_property -dict [list CONFIG.PCW_USE_M_AXI_GP0 {1} \
                         CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ $fclk_mhz] $ps
if {![catch {get_property CONFIG.PCW_ACT_FPGA0_PERIPHERAL_FREQMHZ $ps} actual]} {
    puts "FCLK_CLK0: trazeno $fclk_mhz MHz, dobijeno $actual MHz"
}

# pet blok memorija: x, y, m (polozaji i mase) i ax, ay (ubrzanja)
set memories {x y m ax ay}
foreach m $memories {
    set ctrl [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_bram_ctrl axi_bram_ctrl_$m]
    set_property -dict [list CONFIG.SINGLE_PORT_BRAM {1} CONFIG.DATA_WIDTH {32} \
                             CONFIG.PROTOCOL {AXI4LITE}] $ctrl
    set mem [create_bd_cell -type ip -vlnv xilinx.com:ip:blk_mem_gen bram_$m]
    set_property -dict [list CONFIG.use_bram_block {BRAM_Controller} \
                             CONFIG.Memory_Type {True_Dual_Port_RAM}] $mem
    connect_bd_intf_net [get_bd_intf_pins $ctrl/BRAM_PORTA] [get_bd_intf_pins $mem/BRAM_PORTA]
}

# GPIO (tabela "Blokovi AXI GPIO" u uputstvu)
set g [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio axi_gpio_ctrl]
set_property -dict [list CONFIG.C_IS_DUAL {1} \
                         CONFIG.C_ALL_OUTPUTS {1}   CONFIG.C_GPIO_WIDTH {32} \
                         CONFIG.C_ALL_OUTPUTS_2 {1} CONFIG.C_GPIO2_WIDTH {32}] $g
set g [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio axi_gpio_param]
set_property -dict [list CONFIG.C_IS_DUAL {1} \
                         CONFIG.C_ALL_OUTPUTS {1}   CONFIG.C_GPIO_WIDTH {32} \
                         CONFIG.C_ALL_INPUTS_2 {1}  CONFIG.C_GPIO2_WIDTH {32}] $g
set g [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio axi_gpio_cycles]
set_property -dict [list CONFIG.C_IS_DUAL {0} \
                         CONFIG.C_ALL_INPUTS {1}    CONFIG.C_GPIO_WIDTH {32}] $g

# omotac (VHDL modul iz projekta)
set wrapper [create_bd_cell -type module -reference nbody_bd_wrapper wrapper]

# AXI veze: procesor -> interkonekcija -> kontroleri i GPIO (takt i reset automatski)
set axi_blocks {}
foreach m $memories { lappend axi_blocks axi_bram_ctrl_$m }
lappend axi_blocks axi_gpio_ctrl axi_gpio_param axi_gpio_cycles
foreach s $axi_blocks {
    apply_bd_automation -rule xilinx.com:bd_rule:axi4 \
        -config [list Master {/ps7/M_AXI_GP0} Slave "/$s/S_AXI" Clk_master {Auto} \
                      Clk_slave {Auto} Clk_xbar {Auto} intc_ip {New AXI Interconnect} \
                      ddr_seg {Auto} master_apm {0}] \
        [get_bd_intf_pins $s/S_AXI]
}

# port B memorija -> omotac
# Omotac treba da bude Master (kao BRAM kontroler). Ako ga Vivado prepozna kao
# Slave ili ga ne prepozna kao interfejs (zavisi od verzije alata), pinovi se
# povezuju pojedinacno. Izlazni registar memorija je u omotacu, pa je ponasanje isto.
proc connect_bram {m} {
    set name BRAM_[string toupper $m]
    set ifc [get_bd_intf_pins -quiet wrapper/$name]
    if {$ifc eq ""} {
        set mode "nije prepoznat kao interfejs"
    } else {
        set mode [get_property MODE $ifc]
    }
    puts "wrapper/$name: $mode"
    if {$mode eq "Master"} {
        connect_bd_intf_net $ifc [get_bd_intf_pins bram_$m/BRAM_PORTB]
    } else {
        puts "wrapper/$name: povezujem pinove pojedinacno"
        foreach {o b} {clk clkb rst rstb en enb we web addr addrb din dinb dout doutb} {
            connect_bd_net [get_bd_pins wrapper/bram_${m}_$o] [get_bd_pins bram_$m/$b]
        }
    }
}
puts "Interfejsi omotaca: [get_bd_intf_pins -quiet wrapper/*]"
foreach m $memories {
    connect_bram $m
}

# GPIO <-> omotac
connect_bd_net [get_bd_pins axi_gpio_ctrl/gpio_io_o]   [get_bd_pins wrapper/gpio_ctrl]
connect_bd_net [get_bd_pins axi_gpio_ctrl/gpio2_io_o]  [get_bd_pins wrapper/gpio_n]
connect_bd_net [get_bd_pins axi_gpio_param/gpio_io_o]  [get_bd_pins wrapper/gpio_eps2]
connect_bd_net [get_bd_pins wrapper/gpio_status]        [get_bd_pins axi_gpio_param/gpio2_io_i]
connect_bd_net [get_bd_pins wrapper/gpio_cycles]        [get_bd_pins axi_gpio_cycles/gpio_io_i]

# takt i reset omotaca: isti takt kao AXI blokovi, reset iz bloka Processor System Reset
set rst_block [lindex [get_bd_cells -filter {VLNV =~ "*proc_sys_reset*"}] 0]
connect_bd_net [get_bd_pins ps7/FCLK_CLK0] [get_bd_pins wrapper/clk]
connect_bd_net [get_bd_pins $rst_block/peripheral_aresetn] [get_bd_pins wrapper/resetn]

# adrese: svaka memorija 4 KB (1024 reci od 32 bita)
assign_bd_address
foreach seg [get_bd_addr_segs -quiet ps7/Data/*bram_ctrl*] {
    set_property range 4K $seg
}

regenerate_bd_layout
validate_bd_design
save_bd_design

# HDL omotac celog Block Design-a postaje vrh hijerarhije
set bd_file [get_files nbody.bd]
set top_wrapper [make_wrapper -files $bd_file -top]
if {$top_wrapper eq "" || ![file exists $top_wrapper]} {
    # starije i novije verzije Vivada omotac smestaju u .srcs, odnosno .gen direktorijum
    set top_wrapper [lindex [glob -nocomplain $dir/$project_name/*/sources_1/bd/nbody/hdl/nbody_wrapper.vhd] 0]
}
add_files -norecurse $top_wrapper
set_property top nbody_wrapper [current_fileset]
update_compile_order -fileset sources_1

puts ""
puts "Projekat je napravljen: $dir/$project_name"
puts "Sledeci korak: Flow Navigator -> PROGRAM AND DEBUG -> Generate Bitstream"
puts "Zatim kopirati nbody_wrapper.bit (u .runs/impl_1) i nbody.hwh (u .gen ili .srcs,"
puts "sources_1/bd/nbody/hw_handoff) i preimenovati ih u nbody.bit i nbody.hwh."

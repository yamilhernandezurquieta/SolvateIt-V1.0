# ==================================================================
# ==================================================================
# Parameters
# ==================================================================
# ==================================================================

set target_distance           2.4 ;# Ideal distance between centers of solvent molecules (Å) (default 2.6)
set Solvent_tolerance         0.2 ;# Minimum gap between solvent surfaces and tolerance from taget distance (Å)
set expansion_sas_factor      2.7 ;# SAS Expansion Factor
set expand_ses_value          0.6 ;# SES Expansion Factor
set probe_radius              1.5 ;# Expansion factor for number of solvent molecules
set min_atomic_distance       2.0 ;# Distance between solvent molecules (Å) (default 2.4)
set min_solvent_distance      1.8 ;# Minimum atom-to-atom distance between solvent molecules
set min_solute_distance       2.4 ;# Minimum atom-to-atom distance to solute molecule
set max_consecutive_failures  100 ;# Stop after this many failed placement attempts
set max_rotation_attempts     400 ;# Maximum number of rotation in each trial location of the solvent molecule
set solvent_buffer            0.0 ;# Buffer solvent-solvent distance
# ==================================================================
# ==================================================================
# ==================================================================
# Solvent Selection and Validation
# ==================================================================
# ==================================================================


puts "                                                                              "
puts " ######             ##                       ##                ######   ##    "
puts "##    ##            ##                       ##                  ##     ##    "
puts "##         ######   ##  ##     ##  ######  ######     ######     ##   ######  "
puts " ######   ##    ##  ##   ##   ##        ##   ##      ##    ##    ##     ##    "
puts "      ##  ##    ##  ##    ## ##    #######   ##      ########    ##     ##    "
puts "##    ##  ##    ##  ##     ###    ##    ##   ##  ##  ##          ##     ##  ##"
puts " ######    ######   ##      #      #######    ####    #######  ######    #### "
puts "                                                                              "
puts "                              ##     ##   ######                              "
puts "                              ##     ##  ##    ##                             "
puts "                              ##     ##        ##                             "
puts "                               ##   ##    ######                              "
puts "                                ## ##    ##                                   "
puts "                                 ###     ##                                   "
puts "                                  #      ########                             "
puts "=============================================================================="
puts ""
puts "                    MOLECULE FILE SELECTION"
puts "                =================================="
puts ""

# ==================================================================
# Solute PDB File Selection
# ==================================================================
puts "     Select the solute (main molecule) PDB file"
puts "----------------------------------------------------"

set solute_file ""

while {1} {
    puts "Please select the solute PDB file..."
    
    # Create and display file selection dialog for solute
    set solute_file [tk_getOpenFile \
        -title "Select Solute PDB File" \
        -filetypes { \
            {"PDB Files" {.pdb}} \
            {"All Files" *} \
        } \
        -parent . \
        -initialdir [pwd] \
    ]
    
    if {$solute_file != "" && [file exists $solute_file]} {
        set filename [file tail $solute_file]
        puts " ===  Selected solute: $filename  ==="
		# puts $log "User selected solute: $solute_file"
        break
    } elseif {$solute_file != ""} {
        puts "ERROR: The selected file does not exist. Please try again."
        set solute_file ""
    } else {
        puts "ERROR: No file selected. You must select a solute PDB file to continue."
        puts "Please select the solute PDB file:"
    }
}

puts ""

# ==================================================================
# Solvent Selection Interface
# ==================================================================
puts "    Configure solvent types"
puts "--------------------------------"

# Ask user for number of solvents
while {1} {
    puts "How many different solvent types would you like to place around the solute?"
    puts "Please enter 1, 2, or 3:"
    flush stdout
    gets stdin num_solvents_input
    
    if {$num_solvents_input == 1 || $num_solvents_input == 2 || $num_solvents_input == 3} {
        set requested_solvents $num_solvents_input
        break
    } else {
        puts ""
        puts "ERROR: Invalid input. Please enter only 1, 2, or 3."
        puts ""
    }
}

puts ""
puts "You have selected to use $requested_solvents solvent type(s)."
puts "Please select the PDB files for each solvent using the file dialogs:"
puts ""

# Initialize solvent files
set solvent1_file ""
set solvent2_file ""  
set solvent3_file ""

# Collect solvent files using GUI file dialogs
for {set i 1} {$i <= $requested_solvents} {incr i} {
    puts "Please select PDB file for solvent $i..."
    
    # Create and display file selection dialog
    set solvent_file [tk_getOpenFile \
        -title "Select Solvent $i PDB File" \
        -filetypes { \
            {"PDB Files" {.pdb}} \
            {"All Files" *} \
        } \
        -parent . \
        -initialdir [pwd] \
    ]
    
    if {$solvent_file != ""} {
        set solvent${i}_file $solvent_file
        set filename [file tail $solvent_file]
        puts " ===  Selected for solvent $i: $filename  ==="
       # puts $log "User selected solvent $i: $solvent_file"
    } else {
        set solvent${i}_file ""
        puts "No file selected for solvent $i"
        # puts $log "User canceled selection for solvent $i"
    }
    
    puts ""
}

puts "File selection completed."
puts ""



# ==================================================================
# Coverage Configuration  
# ==================================================================
puts "        Coverage configuration"
puts "----------------------------------------"

while {1} {
    puts "Enter total coverage percentage (default: 85):"
    flush stdout
    gets stdin coverage_input
    
    if {$coverage_input == ""} {
        set total_coverage 85
        break
    } elseif {[string is double $coverage_input] && $coverage_input >= 0 && $coverage_input <= 100} {
        set total_coverage $coverage_input
        break
    } else {
        puts "ERROR: Please enter a number between 0 and 100."
    }
}

puts "Total coverage set to: $total_coverage%"
puts ""

# Set default coverage distributions based on number of solvents
if {$requested_solvents == 1} {
	# For single solvent, automatically use 100%
    set coverage_solvent1 100
    set coverage_solvent2 0
    set coverage_solvent3 0
    puts "Using 100% coverage for the single solvent."
} elseif {$requested_solvents == 2} {
    # For two solvents, ask for distribution
    puts "Please specify the coverage distribution for the two solvents."
    puts "The percentages must sum to 100%."
    
    while {1} {
        puts ""
        puts "Enter coverage percentage for solvent 1 ([file rootname [file tail $solvent1_file]]):"
        flush stdout
        gets stdin cov1_input
        
        if {[string is double $cov1_input] && $cov1_input >= 0 && $cov1_input <= 100} {
            set coverage_solvent1 $cov1_input
            set coverage_solvent2 [expr {100 - $cov1_input}]
            
            puts "Coverage distribution:"
            puts "  - Solvent 1 ([file rootname [file tail $solvent1_file]]): $coverage_solvent1%"
            puts "  - Solvent 2 ([file rootname [file tail $solvent2_file]]): $coverage_solvent2%"
            
            puts ""
            puts "Is this distribution correct? (yes/no):"
            flush stdout
            gets stdin confirm_dist
            
            set confirm_dist [string tolower [string trim $confirm_dist]]
            if {$confirm_dist == "yes" || $confirm_dist == "y"} {
                break
            } else {
                puts "Let's try again..."
            }
        } else {
            puts "ERROR: Please enter a valid percentage between 0 and 100."
        }
    }
    
} else {
    # For three solvents, ask for distribution
    puts "Please specify the coverage distribution for the three solvents."
    puts "The percentages must sum to 100%."
    
    while {1} {
        puts ""
        puts "Enter coverage percentage for solvent 1 ([file rootname [file tail $solvent1_file]]):"
        flush stdout
        gets stdin cov1_input
        
        puts "Enter coverage percentage for solvent 2 ([file rootname [file tail $solvent2_file]]):"
        flush stdout
        gets stdin cov2_input
        
        puts "Enter coverage percentage for solvent 3 ([file rootname [file tail $solvent3_file]]):"
        flush stdout
        gets stdin cov3_input
        
        # Validate inputs
        set valid 1
        if {![string is double $cov1_input] || $cov1_input < 0 || $cov1_input > 100} {
            puts "ERROR: Solvent 1 percentage must be between 0 and 100."
            set valid 0
        }
        if {![string is double $cov2_input] || $cov2_input < 0 || $cov2_input > 100} {
            puts "ERROR: Solvent 2 percentage must be between 0 and 100."
            set valid 0
        }
        if {![string is double $cov3_input] || $cov3_input < 0 || $cov3_input > 100} {
            puts "ERROR: Solvent 3 percentage must be between 0 and 100."
            set valid 0
        }
        
        if {$valid} {
            set sum [expr {$cov1_input + $cov2_input + $cov3_input}]
            if {abs($sum - 100.0) > 0.01} {
                puts "ERROR: Percentages sum to $sum% but must equal 100%."
                set valid 0
            }
        }
        
        if {$valid} {
            set coverage_solvent1 $cov1_input
            set coverage_solvent2 $cov2_input
            set coverage_solvent3 $cov3_input
            
            puts ""
            puts "Coverage distribution:"
            puts "  - Solvent 1 ([file rootname [file tail $solvent1_file]]): $coverage_solvent1%"
            puts "  - Solvent 2 ([file rootname [file tail $solvent2_file]]): $coverage_solvent2%"
            puts "  - Solvent 3 ([file rootname [file tail $solvent3_file]]): $coverage_solvent3%"
            puts "  Total: $sum%"
            
            puts ""
            puts "Is this distribution correct? (yes/no):"
            flush stdout
            gets stdin confirm_dist
            
            set confirm_dist [string tolower [string trim $confirm_dist]]
            if {$confirm_dist == "yes" || $confirm_dist == "y"} {
                break
            } else {
                puts "Let's try again..."
            }
        } else {
            puts "Please correct the percentages and try again."
        }
    }
}

puts ""

# ==================================================================
# Detect available solvents with enhanced validation
# ==================================================================
set available_solvents {}
set solvent_files {}
set solvent_names {}
set found_solvents 0

# puts $log "User requested $requested_solvents solvent(s)"

# Check each solvent file and create nice display names
if {[file exists $solvent1_file] && $solvent1_file != ""} {
    lappend available_solvents "solvent1"
    lappend solvent_files $solvent1_file
    set name1 [file rootname [file tail $solvent1_file]]
    lappend solvent_names $name1
    # puts $log "Solvent 1 confirmed: $solvent1_file (name: $name1)"
    incr found_solvents
    puts "=== Solvent 1: $name1 ([file tail $solvent1_file])"
} else {
    # puts $log "WARNING: Solvent 1 file not available: $solvent1_file"
    lappend solvent_names ""
    puts " Solvent 1: Not selected"
}

if {[file exists $solvent2_file] && $solvent2_file != ""} {
    lappend available_solvents "solvent2" 
    lappend solvent_files $solvent2_file
    set name2 [file rootname [file tail $solvent2_file]]
    lappend solvent_names $name2
    # puts $log "Solvent 2 confirmed: $solvent2_file (name: $name2)"
    incr found_solvents
    puts "=== Solvent 2: $name2 ([file tail $solvent2_file])"
} else {
    # puts $log "WARNING: Solvent 2 file not available: $solvent2_file"
    lappend solvent_names ""
    if {$requested_solvents >= 2} {
        puts " Solvent 2: Not selected"
    }
}

if {[file exists $solvent3_file] && $solvent3_file != ""} {
    lappend available_solvents "solvent3"
    lappend solvent_files $solvent3_file
    set name3 [file rootname [file tail $solvent3_file]]
    lappend solvent_names $name3
    # puts $log "Solvent 3 confirmed: $solvent3_file (name: $name3)"
    incr found_solvents
    puts "=== Solvent 3: $name3 ([file tail $solvent3_file])"
} else {
    # puts $log "WARNING: Solvent 3 file not available: $solvent3_file"
    lappend solvent_names ""
    if {$requested_solvents >= 3} {
        puts " Solvent 3: Not selected"
    }
}

puts ""

# Validation: Check if found solvents match requested solvents
if {$found_solvents == 0} {
    puts ""
    puts "================================================================"
    puts "           ERROR: No Solvent Files Selected"
    puts "================================================================"
    puts "         No solvent PDB files were selected."
    puts "  The program cannot continue without at least one solvent file."
    puts ""
    error "    ERROR: No solvent files selected. Program terminated."
}

if {$found_solvents != $requested_solvents} {
    puts ""
    puts "================================================================"
    puts "      WARNING: Solvent File Selection Mismatch"
    puts "================================================================"
    puts "You requested $requested_solvents solvent(s) but only selected $found_solvents file(s)."
    puts ""
    puts "             Selected solvent files:"
    foreach solvent $available_solvents {
        set idx [string range $solvent end end]
        set file [set solvent${idx}_file]
        set name [file tail $file]
        set display_name [file rootname $name]
        puts "  - $display_name ($name)"
    }
    puts ""
    puts "Would you like to continue forming the first solvation layer"
    puts "with only the $found_solvents selected solvent file(s)?"
    puts ""
    puts "Enter 'Yes' to continue or 'No' to stop the program:"
    flush stdout
    gets stdin continue_choice
    
    set continue_choice [string tolower [string trim $continue_choice]]
    
    if {$continue_choice == "yes" || $continue_choice == "y"} {
        # puts $log "User chose to continue with $found_solvents selected solvent(s) instead of requested $requested_solvents"
        puts ""
        puts "Continuing with $found_solvents solvent(s)..."
        puts ""
    } else {
        # puts $log "User chose to stop due to solvent selection mismatch (requested: $requested_solvents, selected: $found_solvents)"
        puts ""
        puts "Program terminated by user request."
        puts "Please restart and select the correct number of solvent files."
        error "Solvent selection mismatch - user requested termination"
    }
}

set num_solvents [llength $available_solvents]
# puts $log "Working with $num_solvents solvent(s): $available_solvents"

# ==================================================================
# Surface Visualization and Saving Configuration
# ==================================================================
puts "STEP 5: Surface visualization and saving options"
puts "------------------------------------------------"

# Ask about surface visualization
while {1} {
    puts "Would you like to visualize the surfaces (SEA, SES, SAS) in VMD?"
    puts "This will create 3D representations of the molecular surfaces."
    puts "Enter 'Yes' or 'No' (default: No):"
    flush stdout
    gets stdin visualize_input
    
    set visualize_input [string tolower [string trim $visualize_input]]
    
    if {$visualize_input == ""} {
        set visualize_surfaces "No"
        break
    } elseif {$visualize_input == "yes" || $visualize_input == "y"} {
        set visualize_surfaces "Yes"
        break
    } elseif {$visualize_input == "no" || $visualize_input == "n"} {
        set visualize_surfaces "No"
        break
    } else {
        puts "ERROR: Please enter 'Yes' or 'No'."
    }
}

puts "Surface visualization: $visualize_surfaces"
puts ""

# Ask about surface saving
while {1} {
    puts "Would you like to save the surface points to files?"
    puts "This will create XYZ files containing SEA, SES, and SAS surface points."
    puts "Enter 'Yes' or 'No' (default: No):"
    flush stdout
    gets stdin save_input
    
    set save_input [string tolower [string trim $save_input]]
    
    if {$save_input == ""} {
        set save_surfaces "No"
        break
    } elseif {$save_input == "yes" || $save_input == "y"} {
        set save_surfaces "Yes"
        break
    } elseif {$save_input == "no" || $save_input == "n"} {
        set save_surfaces "No"
        break
    } else {
        puts "ERROR: Please enter 'Yes' or 'No'."
    }
}

puts "Surface saving: $save_surfaces"
puts ""

# Explain what each option does
if {$visualize_surfaces == "Yes" || $save_surfaces == "Yes"} {
    puts "Surface definitions:"
    puts "  - SEA (Solvent Excluded Area): Molecular surface with probe radius"
    puts "  - SES (Solvent Excluded Surface): Points defining the solvent-accessible boundary"
    puts "  - SAS (Solvent Accessible Surface): Expanded surface for solvent placement"
    puts ""
}

# ==================================================================
# System Name Configuration
# ==================================================================
puts "STEP 6: System naming"
puts "---------------------"

set system_name_default [file rootname [file tail $solute_file]]
puts "Enter a name for your system (this will be used for output files):"
puts "Default: $system_name_default"
flush stdout
gets stdin system_name_input

if {$system_name_input != ""} {
    set system_name [string trim $system_name_input]
    # Remove any spaces and replace with underscores for filename safety
    regsub -all {\\s+} $system_name "_" system_name
} else {
    set system_name $system_name_default
}

puts "System name: $system_name"
puts ""

# ==================================================================
# Initialize logging after solvent selection
# ==================================================================
set loop 0.0
set loop_coverage 0.0 
set sum_covered_points 0.0
set log [open "R-$system_name.log" w]
set start_time [clock seconds]
set timestamp [clock format $start_time -format "%d-%m-%Y %H:%M:%S"]

puts $log "                                                                              "
puts $log " ######             ##                       ##                ######   ##    "
puts $log "##    ##            ##                       ##                  ##     ##    "
puts $log "##         ######   ##  ##     ##  ######  ######     ######     ##   ######  "
puts $log " ######   ##    ##  ##   ##   ##        ##   ##      ##    ##    ##     ##    "
puts $log "      ##  ##    ##  ##    ## ##    #######   ##      ########    ##     ##    "
puts $log "##    ##  ##    ##  ##     ###    ##    ##   ##  ##  ##          ##     ##  ##"
puts $log " ######    ######   ##      #      #######    ####    #######  ######    #### "
puts $log "                                                                              "
puts $log "                              ##     ##   ######                              "
puts $log "                              ##     ##  ##    ##                             "
puts $log "                              ##     ##        ##                             "
puts $log "                               ##   ##    ######                              "
puts $log "                                ## ##    ##                                   "
puts $log "                                 ###     ##                                   "
puts $log "                                  #      ########                             "
puts $log "=============================================================================="

# ==================================================================
# Final Configuration Summary
# ==================================================================
puts ""
puts "================================================================"
puts "            CONFIGURATION SUMMARY"
puts "================================================================"
puts "System name: $system_name"
puts "Solute file: [file tail $solute_file]"
puts "Total solvents: $num_solvents"
puts "Total coverage: $total_coverage%"
puts "Surface visualization: $visualize_surfaces"
puts "Surface saving: $save_surfaces"
puts ""
puts "Selected molecules:"
puts "  - Solute: [file rootname [file tail $solute_file]]"
foreach solvent $available_solvents {
    set idx [string range $solvent end end]
    set file [set solvent${idx}_file]
    set name [file tail $file]
    set display_name [file rootname $name]
    puts "  - Solvent $idx: $display_name"
}
puts "================================================================"
puts ""
puts "Coverage distribution:"
if {$requested_solvents == 1} {
    puts "  - Solvent 1: 100%"
} elseif {$requested_solvents == 2} {
    puts "  - Solvent 1: $coverage_solvent1%"
    puts "  - Solvent 2: $coverage_solvent2%"
} else {
    puts "  - Solvent 1: $coverage_solvent1%"
    puts "  - Solvent 2: $coverage_solvent2%"
    puts "  - Solvent 3: $coverage_solvent3%"
}
puts "================================================================"
puts ""

puts $log ""
puts $log "================================================================"
puts $log "            CONFIGURATION SUMMARY"
puts $log "================================================================"
puts $log "System name: $system_name"
puts $log "Solute file: [file tail $solute_file]"
puts $log "Total solvents: $num_solvents"
puts $log "Total coverage: $total_coverage%"
puts $log "Surface visualization: $visualize_surfaces"
puts $log "Surface saving: $save_surfaces"
puts $log ""
puts $log "Selected molecules:"
puts $log "  - Solute: [file rootname [file tail $solute_file]]"
foreach solvent $available_solvents {
    set idx [string range $solvent end end]
    set file [set solvent${idx}_file]
    set name [file tail $file]
    set display_name [file rootname $name]
    puts $log "  - Solvent $idx: $display_name"
}
puts $log "================================================================"
puts $log ""
puts $log "Coverage distribution:"
if {$requested_solvents == 1} {
    puts $log "  - Solvent 1: 100%"
} elseif {$requested_solvents == 2} {
    puts $log "  - Solvent 1: $coverage_solvent1%"
    puts $log "  - Solvent 2: $coverage_solvent2%"
} else {
    puts $log "  - Solvent 1: $coverage_solvent1%"
    puts $log "  - Solvent 2: $coverage_solvent2%"
    puts $log "  - Solvent 3: $coverage_solvent3%"
}
puts $log "================================================================"
puts $log ""

# Final confirmation before proceeding
puts "Is this configuration correct? (yes/no):"
flush stdout
gets stdin final_confirm

set final_confirm [string tolower [string trim $final_confirm]]
if {$final_confirm != "yes" && $final_confirm != "y"} {
    puts $log "User canceled after final configuration review"
    puts ""
    puts "Configuration canceled by user."
    puts "Please restart the program to begin again."
    error "User canceled configuration"
}

puts ""
puts "Configuration confirmed. Proceeding with solvation layer formation..."
puts ""


puts $log " Solvation process started"
puts $log " User requested solvents: $requested_solvents"
puts $log " Available solvents: $num_solvents"
puts $log " Solvent files: $solvent_files"
flush $log
set pdb_created "R-$system_name.pdb"
set solvation_sphere "RS-$system_name.pdb"
set ses_pdb "SES-$system_name.pdb"    
set sas_pdb "SAS-$system_name.pdb"    

proc log_msg {msg} {
    global log
    set timestamp [clock format [clock seconds] -format "%d-%m-%Y %H:%M:%S"]
    puts $log "\[$timestamp\] $msg"
    flush $log
}


# Detect available solvents
set available_solvents {}
set solvent_files {}
set solvent_names {}

if {[file exists $solvent1_file] && $solvent1_file != ""} {
    lappend available_solvents "solvent1"
    lappend solvent_files $solvent1_file
	set name1 [file rootname $solvent1_file]
    lappend solvent_names $name1
    log_msg "Solvent 1 detected: $solvent1_file (name: $name1)"
} else {
    log_msg "WARNING: Solvent 1 file not available: $solvent1_file"
	lappend solvent_names ""
}

if {[file exists $solvent2_file] && $solvent2_file != ""} {
    lappend available_solvents "solvent2" 
    lappend solvent_files $solvent2_file
	set name2 [file rootname $solvent2_file]
    lappend solvent_names $name2
    log_msg "Solvent 2 detected: $solvent2_file (name: $name2)"
} else {
    log_msg "WARNING: Solvent 2 file not available: $solvent2_file"
	lappend solvent_names ""
}

if {[file exists $solvent3_file] && $solvent3_file != ""} {
    lappend available_solvents "solvent3"
    lappend solvent_files $solvent3_file
	set name3 [file rootname $solvent3_file]
    lappend solvent_names $name3
    log_msg "Solvent 3 detected: $solvent3_file (name: $name3)"
} else {
    log_msg "WARNING: Solvent 3 file not available: $solvent3_file"
	lappend solvent_names ""
}

set num_solvents [llength $available_solvents]
log_msg "Working with $num_solvents solvent(s): $available_solvents"

if {$num_solvents == 0} {
    error "ERROR: No solvent files available. Please provide at least one solvent file."
}


# Start second part of Solvateit
package require topotools

# Select background be white
color Display Background white

# change colors definitions
color change rgb gray 0.35 0.35 0.35

# Select color of atoms
color Name C gray
color Name H silver

# Work's Name
set Name "$system_name in $total_coverage % of ocupation"

# ==================================================================
# Ensure coverage variables exist with default values
# ==================================================================
if {![info exists coverage_solvent2]} { set coverage_solvent2 0 }
if {![info exists coverage_solvent3]} { set coverage_solvent3 0 }

# ==================================================================
# Coverage normalization and validation
# ==================================================================
proc normalize_coverages {total_cov cov1 cov2 cov3 num_solvents} {
    set sum_individual [expr {$cov1 + $cov2 + $cov3}]
    
    if {$sum_individual == 0} {
        # If all zero, distribute equally
        set equal_share [expr {100.0 / $num_solvents}]
        set cov1 $equal_share
        set cov2 $equal_share  
        set cov3 $equal_share
        set sum_individual 100.0
    }
    
    # Normalize to sum to 100%
    if {abs($sum_individual - 100.0) > 0.01} {
        set scale [expr {100.0 / $sum_individual}]
        set cov1 [expr {$cov1 * $scale}]
        set cov2 [expr {$cov2 * $scale}]
        set cov3 [expr {$cov3 * $scale}]
    }
    
    # Calculate actual coverage for each solvent
    set actual_cov1 [expr {$total_cov * $cov1 / 100.0}]
    set actual_cov2 [expr {$total_cov * $cov2 / 100.0}]
    set actual_cov3 [expr {$total_cov * $cov3 / 100.0}]
    
    return [list $cov1 $cov2 $cov3 $actual_cov1 $actual_cov2 $actual_cov3]
}

# Normalize coverages based on available solvents
lassign [normalize_coverages $total_coverage $coverage_solvent1 $coverage_solvent2 $coverage_solvent3 $num_solvents] \
    coverage_solvent1 coverage_solvent2 coverage_solvent3 actual_cov1 actual_cov2 actual_cov3

log_msg "Normalized coverages:"
log_msg "  Solvent 1: $coverage_solvent1% of total -> $actual_cov1% actual coverage"
log_msg "  Solvent 2: $coverage_solvent2% of total -> $actual_cov2% actual coverage" 
log_msg "  Solvent 3: $coverage_solvent3% of total -> $actual_cov3% actual coverage"
log_msg "  Total target coverage: $total_coverage%"

# Enhanced error handling
proc try_operation {operation} {
    if {[catch {uplevel 1 $operation} err]} {
        log_msg "ERROR: $err"
        return 0
    }
    return 1
}

set organic_atoms {}
set organic_atoms_relative {}

# Check for CUDA devices
set cuda_devices [vmdinfo numcudadevices]

# Log the rendering mode
if {$cuda_devices > 0} {
    log_msg "GPU acceleration is available and will be used for rendering."
    set env(TACHYON_GPU) 1
    render TachyonL-OptiX
} else {
    log_msg "GPU acceleration is not available. Rendering will use the CPU."
    render TachyonInternal
}

# ==================================================================
# Function to get van der Waals radius for an element
# ==================================================================
proc get_vdw_radius {element} {
    switch -exact $element {
        "H" { return 1.0}
		"He" { return 1.4}
		"Li" { return 1.82}
		"Be" { return 1.53}
		"B" { return 1.92}
        "C" { return 1.7}
		"N" { return 1.55}
        "O" { return 1.52}
        "F" { return 1.47}
		"Ne" {return 1.54}
		"Na" { return 2.27}
		"Mg" { return 1.73}
		"Al" { return 1.84}
		"Si" { return 2.10}
        "P" { return 1.8}
		"S" { return 1.8}
		"Cl" { return 1.75}
        "Ar" { return 1.88}
		"K" { return 2.75}
        "Ca" { return 2.31}
		"Sc" { return 2.11}
		"Fe" { return 1.26}
		"Ni" { return 1.63}
		"Cu" { return 1.40}
		"Zn" { return 1.39}
		"Ga" { return 1.87}
		"Ge" { return 2.11}
		"As" { return 1.85}
		"Se" { return 1.9}
		"Br" { return 1.85}
		"Kr" { return 2.02}
		"Ag" {return 1.72}
		"Cd" { return 1.58}
        "Sn" {return 2.17}
		"I" { return 1.98}
        "Cs" { return 3.43}
		"Pt" { return 2.75}
		"Au" { return 1.66}
		"Hg" { return 1.55}
		"Ti" { return 1.96}
		"Pb" {return 2.02}
        default { return 1.5}
    }
}

log_msg "                                                                                          "
log_msg "           $$$$$$     $$                           $$      $$                             "
log_msg "          $$    $$    $$                           $$                                     "
log_msg "          $$        $$$$$$     $$$$$$    $$$$$$  $$$$$$    $$  $$$$$$$    $$$$$$          "
log_msg "           $$$$$$     $$            $$  $$    $$   $$      $$  $$    $$  $$    $$         "
log_msg "                $$    $$       $$$$$$$  $$         $$      $$  $$    $$  $$    $$         "
log_msg "          $$    $$    $$  $$  $$    $$  $$         $$  $$  $$  $$    $$  $$    $$         "
log_msg "           $$$$$$      $$$$    $$$$$$$  $$          $$$$   $$  $$    $$   $$$$$$$         "
log_msg "                                                                               $$         "
log_msg "                                                                         $$    $$         "
log_msg "                                                                          $$$$$$          "
log_msg "                                                                                          "

log_msg "                                      WNXXKKNWW    WNXXXNW                                "
log_msg "                                     NNNX0kdddOKXNXK0OOkkkKW                              "
log_msg "                                    WXXX0dc,,',,l0XNNXKOkxx0W                             "
log_msg "                                    WXOo;'.''''.;kXNNXK0OxdkN                             "
log_msg "                                     Nd,'''''''.':x000OkxddOW                             "
log_msg "                                     0c''''''''...,coddddx0N                              "
log_msg "                                     0:.'''..........':xXNW                               "
log_msg "                                     No'..............cK                                  "
log_msg "                                     WXd,............lKW                                  "
log_msg "                                       W0d:'.....';lON                                    "
log_msg "                                         WNKOkkO0KNW                                      "
log_msg "                                           WXOKW                                          "
log_msg "                                           WKOKW                                          "
log_msg "                                           W0dOW                                          "
log_msg "                                           W0dOW                                          "
log_msg "                                           WKk0W                                          "
log_msg "                                           WKkKW                                          "
log_msg "                                         WWNXKXNW                                         "
log_msg "                                       WNXK0OOkkOKW                                       "
log_msg "                                      WNXXK0OkkxdokN                                      "
log_msg "                                      WXNWKxoloddll0W                                     "
log_msg "                                      NXKX0kdoddlc;:xXW                                   "
log_msg "                                     Nklldooc:::,'...c0W                                  "
log_msg "                                    W0:''''''.........lX                                  "
log_msg "    WXK00XXKKKXW         WWWNNNKXWKKWx,'''''.......':cok0XW                               "
log_msg "  W0o:,':x00kdokNWXXW0KX0X0KX0XKXWNNWO;.'.........ck00OxdokN                              "
log_msg " WO:'''';kX0xo:lKWKXWNNWWW           Nx,........,dKKOxdddllOW                             "
log_msg " Nd''''.':ddlclOW                     NOl,......c0XXOddodlckW                             "
log_msg " WO:.......,o0NW                      WWWKOdlcclx000OkxdolxX                              "
log_msg "  WOc,....'oX                        X0N     WWW WX0Okkxk00KW                             "
log_msg "   WKOdlccdX                       WK0N             WWNWW XK0KW                           "
log_msg "    WX0Ok0N                       N00W                      NNK0NW      WWNNWW            "
log_msg "                                WK0NW                         WN0KXNWWKxoc::cldOXW        "
log_msg "                            WNXKK00XW                            WK00o,........,:kN       "
log_msg "                          WXXXXK0OxxON                            WO:'''''',:odxooxKW     "
log_msg "                      WKkolc:cloxkxdoOW                           Xl'''''';xKXX0OxolkN    "
log_msg "                    WKo:;;::;,'..,cllOW                           Kc..''.'o0XNX0Oxo:c0    "
log_msg "                   WOc:okkkxdoc:'..,dX                            Nd'....'lO000kxoc:c0    "
log_msg "                   Xl:k0XXX0Oxdlc,..xW                             Xo'....,lxxxdlc:ckN    "
log_msg "                   Kclk0XXXK0kxoc;..dW                              Nx;.....';:cldOXW     "
log_msg "                   Xo:oxkOOkxxol:,.'O                                Nkl:;;,;;:lkN        "
log_msg "                   WKo:clllllc:;'.'xW                                 NOdlcccldON         "
log_msg "                     Nkl;,,,,''';oKW                                    WXK0KXW           "
log_msg "                      WNOoc;;;cxXW                                                        "
log_msg "                        WXK00KXW                                                          "
log_msg "                                                                                          "
log_msg "                                                                                          "
log_msg "                ##         ######   #######          ######   ########                    "
log_msg "                ##        ##    ##  ##    ##        ##    ##     ##                       "  
log_msg "                ##        ##    ##  ##    ##        ##    ##     ##                       "  
log_msg "                ##        ########  #######         ##    ##     ##                       "  
log_msg "                ##        ##    ##  ##    ##        ##    ##     ##                       "  
log_msg "                ##        ##    ##  ##    ##        ## ## ##     ##                       "  
log_msg "                ########  ##    ##  #######          ######      ##                       "  
log_msg "                                                         ###                              " 
log_msg "                                                                                          "
log_msg "                                                                                          "
log_msg "                     #######   ##    ##   ######   #######                                "   
log_msg "                     ##    ##  ##    ##  ##    ##  ##    ##                               "
log_msg "                     ##    ##  ##    ##  ##    ##  ##    ##                               "
log_msg "                     #######   ##    ##  ########  #######                                "
log_msg "                     ##    ##  ##    ##  ##    ##  ##                                     "
log_msg "                     ##    ##  ##    ##  ##    ##  ##                                     "
log_msg "                     #######    ######   ##    ##  ##                                     "
log_msg "                                                                                          "
log_msg "                                                          WNK000KNW                       "
log_msg "                                                         XkdllllldON                      "
log_msg "                                                        XxooodoooookN          WNXXXNW    "
log_msg "                                                        KddxdkxxxxddX        WKkdooodkKW  "
log_msg "                                                WW      NkodoooodooON       NOolollooloOW "
log_msg "        NWW                                    NxlkN     N0xoolodxKW        KdldkdoxkoldX "
log_msg "         WWW                                 W0c...l0W     WNXKXNW          XxlodddddolkN "
log_msg "           WNNW                             Nx,.....,dXW                    WXkolllllokXW "
log_msg "            WXXW                          WKl.........lX                      WXK0O0KXW   "
log_msg "             WXN                        WXk;..........lN                                  "
log_msg "             NXN                   WX0ko:,...........,OWKkKW                              "
log_msg "            NXN               NKkolc,................:xl,.lX          WNK000KNW           "
log_msg "           NXW              Nx:'..........................'kW        NOdllllldOXW         "
log_msg "          WXXW            WKl.............................,xW       NkdddoooddokN         "
log_msg "           WXXNNNNNXKXW  Nk;...........;;...............,oKW        XxxkxkxxkkddK         "
log_msg "             WWWWW WXN  Xo'.........'cONXx:'..........,dKW          NOdolooooodON         "
log_msg "                      WO:......;oxxkKN  X0Xk,.......'oKW             N0xdoloox0N          "
log_msg "                  NKOdc'......lKW          O,......'xN    WNXNW        WNXKXNW            "
log_msg "           WNX0Oxl:'........,xN           No......'xW   WWKxoxKNW                         "
log_msg "       WXOdc;'........':loxkKW            0;......:KWWNNXXXK00KKXXNW                      "
log_msg "        NX0kdl:,'.....'cdOXW              O,.....,xXXXNNW    WNXXX0OOKW                   "
log_msg "              WXKk:.......,l0W            0,.....lX_W           WNKxdON                   "
log_msg "                Nx,.........cX            K:.....dW               WXKW                    "
log_msg "               Xo........':dKW            Nl.....oN               WXX                     "
log_msg "             W0:.......;d0N               Wk'....:K               WXN                     "
log_msg "            Nk,.....;oON                   Xc....'O               WXXW                    "
log_msg "           Xd'...,lOXW                     Wk'....dW               WNXXNWWWW              "
log_msg "         WKc..'ckXW                         Xc....lN                  WNX0kkXW            "
log_msg "        WO:':xKW                            Wd....dW                    W0dxKW            "
log_msg "       Nkod0N                               Wd...cX                     WXKKN             "
log_msg "      WXKN                                  Xl..cK                      NXKKW             "
log_msg "                                            0;.lX                       X0OKW             "
log_msg "                                           Nd;xN                       W0doOW             "
log_msg "                                          WOd0W                    WNNNXXKKXW             "
log_msg "                                         N00N                    NXXXNW                   "
log_msg "                                        WXNW                     XXW                      "
log_msg "                                        WW                      WXX                       "
log_msg "                                                                WXX                       "
log_msg "                                   WNNNW      WNNXNNW         WX0k0W                      "
log_msg "                                   WXXKKXKXXNXXNNNNXXXW   WNNXXOddON                      "
log_msg "                                     WNXOdokXWW     WNXKOOOKKXXNNNW                       "
log_msg "                                        NKKNW         WKxdOXWW                            "
log_msg "                                                       WNNW                               "
log_msg "                                                                                          "



# ==================================================================
# Load molecules
# ==================================================================
log_msg $Name
log_msg "----------------------------------------------"
log_msg "Loading molecules..."
puts "----------------------------------------------"
puts "========================================================================="
puts " $$$$$$     $$                           $$      $$                      "
puts "$$    $$    $$                           $$                              "
puts "$$        $$$$$$     $$$$$$    $$$$$$  $$$$$$    $$  $$$$$$$    $$$$$$   "
puts " $$$$$$     $$            $$  $$    $$   $$      $$  $$    $$  $$    $$  "
puts "      $$    $$       $$$$$$$  $$         $$      $$  $$    $$  $$    $$  "
puts "$$    $$    $$  $$  $$    $$  $$         $$  $$  $$  $$    $$  $$    $$  "
puts " $$$$$$      $$$$    $$$$$$$  $$          $$$$   $$  $$    $$   $$$$$$$  "
puts "                                                                     $$  "
puts "                                                               $$    $$  "
puts "                                                                $$$$$$   "
puts "========================================================================="
puts $Name
puts "Loading molecules..."

try_operation {
    mol new $solute_file
    set organic_mol [molinfo top]
    if {$organic_mol == -1} {error "Organic molecule load failed"}
}

set sel_organic [atomselect $organic_mol all]
set organic_atoms [$sel_organic get {x y z}]
# Get original atom radii (CPK) - using standard van der Waals radii
set atom_elements [$sel_organic get element]
set vdw_radii {}
foreach element $atom_elements {
    lappend vdw_radii [get_vdw_radius $element]
}
$sel_organic set radius $vdw_radii

# ==================================================================
# Vector utility functions
# ==================================================================
proc vecdist {v1 v2} {
    return [veclength [vecsub $v1 $v2]]
}

proc vecnorm {v} {
    set len [veclength $v]
    if {$len == 0} {return {0 0 0}}
    return [vecscale [expr {1.0/$len}] $v]
}

# ==================================================================
# Solvent-Excluded Surface (SES) Calculation
# ==================================================================
proc calculate_ses {organic_mol probe_radius grid_spacing} {
    set sel [atomselect $organic_mol all]
    set atom_coords [$sel get {x y z}]
    set atom_radii [$sel get radius]
    $sel delete

    set ses_points {}
    foreach coord $atom_coords radius $atom_radii {
        set expanded_radius [expr {$radius + $probe_radius}]
        set sphere_points [generate_sphere_points $coord $expanded_radius $grid_spacing]
        
        foreach pt $sphere_points {
            set max_penetration 0
            set valid 1
            
            foreach other_coord $atom_coords other_radius $atom_radii {
                if {$other_coord == $coord} continue
                
                set d [vecdist $pt $other_coord]
                set exclusion [expr {$other_radius + $probe_radius}]
                
                # Allow 50% penetration in concave regions
                if {$d < $exclusion} {
                    set penetration [expr {$exclusion - $d}]
                    if {$penetration > 0.5*$probe_radius} {
                        set valid 0
                        break
                    }
                    if {$penetration > $max_penetration} {
                        set max_penetration $penetration
                    }
                }
            }
            
            if {$valid} {
                # Apply small correction for penetrated points
                if {$max_penetration > 0} {
                    set correction [expr {1.0 + $max_penetration/(2.0*$probe_radius)}]
                    set pt [vecscale $pt $correction]
                }
                lappend ses_points $pt
            }
        }
    }
    return $ses_points
}

# ==================================================================
# Solvent-Accessible Surface (SAS) Calculation
# ==================================================================
proc calculate_sas {organic_mol probe_radius grid_spacing expansion_sas_factor} {
    set sel [atomselect $organic_mol all]
    set atom_coords [$sel get {x y z}]
    set atom_radii [$sel get radius]
    $sel delete

    set sas_points {}
    foreach coord $atom_coords radius $atom_radii {
        # Directly use expanded radius for SAS (atomic radius + (expansion_sas_factor * probe radius))
        set expanded_radius [expr {$radius + [expr {$expansion_sas_factor * $probe_radius}]}]
        set sphere_points [generate_sphere_points $coord $expanded_radius $grid_spacing]
        
		foreach pt $sphere_points {
            set max_penetration 0
            set valid 1
            
            foreach other_coord $atom_coords other_radius $atom_radii {
                if {$other_coord == $coord} continue
                
                set d [vecdist $pt $other_coord]
                set exclusion [expr {$other_radius + $probe_radius}]
                
                # Allow 50% penetration in concave regions
                if {$d < $exclusion} {
                    set penetration [expr {$exclusion - $d}]
                    if {$penetration > 0.5*$probe_radius} {
                        set valid 0
                        break
                    }
                    if {$penetration > $max_penetration} {
                        set max_penetration $penetration
                    }
                }
            }
            
            if {$valid} {
                # Apply small correction for penetrated points
                if {$max_penetration > 0} {
                    set correction [expr {1.0 + $max_penetration/(2.0*$probe_radius)}]
                    set pt [vecscale $pt $correction]
                }
                lappend sas_points $pt
			}	
		}
	}
    return $sas_points
}

# ==================================================================
# Calculate number of points based of surface area and spacing
# ==================================================================
proc generate_sphere_points {center radius spacing} {
	set surface_area [expr {4 * 3.14159 * $radius * $radius}]
    set num_points [expr {int($surface_area / ($spacing * $spacing))}]
	if {$num_points < 1000} {set num_points 1000} ;# Minimum points for coverage
    
    set jitter [expr {$spacing * 0.05}]
    
	set points {}
    for {set i 0} {$i < $num_points} {incr i} {
        # Golden spiral distribution
        set z [expr {1.0 - 2.0*$i/($num_points-1)}]
        set r_xy [expr {$radius * sqrt(1.0 - $z*$z)}]
        set phi [expr {3.14159 * (3.0 - sqrt(5.0)) * $i}]
        
        # Add small random displacements
        set jx [expr {rand()*$jitter - $jitter/2.0}]
        set jy [expr {rand()*$jitter - $jitter/2.0}]
        set jz [expr {rand()*$jitter - $jitter/2.0}]
        
        set x [expr {$r_xy * cos($phi) + $jx}]
        set y [expr {$r_xy * sin($phi) + $jy}]
        set z [expr {$radius * $z + $jz}]
        
        lappend points [vecadd $center [list $x $y $z]]
    }
    return $points
}

# ==================================================================
# Enhanced Surface Boundary Projection Function with Expansion
# ==================================================================
proc project_point_to_surface_with_expansion {point atom_coords atom_radii probe_radius expand_ses_value} {
    # Find nearest atom
    set min_dist 1e10
    set nearest_coord {}
    set nearest_radius 0
    
    for {set i 0} {$i < [llength $atom_coords]} {incr i} {
        set coord [lindex $atom_coords $i]
        set radius [lindex $atom_radii $i]
        set d [vecdist $point $coord]
        
        if {$d < $min_dist} {
            set min_dist $d
            set nearest_coord $coord
            set nearest_radius $radius
        }
    }
    
    # Calculate direction vector (point to atom center)
    set dir [vecsub $nearest_coord $point]
    set dir_len [veclength $dir]
    
    if {$dir_len < 1e-6} {
        # Handle degenerate case (point at atom center)
        set dir {1 0 0}
       # set dir_len 1
    }
    
    set dir_norm [vecscale [expr 1.0/$dir_len] $dir]
    
    # For expansion, move directly from original point
    if {$expand_ses_value > 0.0} {
        # Expand along the reverse direction (away from atom)
        set expanded_point [vecadd $point [vecscale $expand_ses_value [vecinvert $dir_norm]]]
        return $expanded_point
    } else {
        # Calculate surface projection
        set surface_dist [expr {$nearest_radius + $probe_radius}]
        set surface_point [vecadd $nearest_coord [vecscale -$surface_dist $dir_norm]]
        return $surface_point
    }
    
    return $point
}

# ==================================================================
# Get solvent display name from solvent number
# ==================================================================
proc get_solvent_display_name {solvent_num} {
    global solvent_names available_solvents
    
    # Extract number from "solventX" 
    set num [string range $solvent_num end end]
    
    # Check if we have a valid name for this solvent
    if {$num >= 1 && $num <= [llength $solvent_names]} {
        set display_name [lindex $solvent_names [expr {$num - 1}]]
        if {$display_name != ""} {
            return $display_name
        }
    }
    
    # Fallback to original name if no display name available
    return $solvent_num
}

# ==================================================================
# Function to calculate molecular center for expansion direction
# ==================================================================
proc calculate_molecular_center {atom_coords} {
    set sum_x 0.0
    set sum_y 0.0
    set sum_z 0.0
    set num_atoms [llength $atom_coords]
    
    foreach coord $atom_coords {
        set sum_x [expr {$sum_x + [lindex $coord 0]}]
        set sum_y [expr {$sum_y + [lindex $coord 1]}]
        set sum_z [expr {$sum_z + [lindex $coord 2]}]
    }
    
    set center_x [expr {$sum_x / $num_atoms}]
    set center_y [expr {$sum_y / $num_atoms}]
    set center_z [expr {$sum_z / $num_atoms}]
    
    return [list $center_x $center_y $center_z]
}

# ==================================================================
# Solute Molecule Analysis
# ==================================================================
try_operation {
    log_msg "Analyzing solute molecule..."
    puts "Analyzing solute molecule..."

	
    # Calculate SES with proper parameters
    set grid_spacing 0.3  ;# Adjusted for better coverage
    set ses_points [calculate_ses $organic_mol $probe_radius $grid_spacing]
    set sas_points [calculate_sas $organic_mol $probe_radius $grid_spacing $expansion_sas_factor] 
    set sas_covered [lrepeat [llength $sas_points] 0]
	set coverage 0.0

	# Get atom information for surface projection
    set atom_coords [$sel_organic get {x y z}]
    set atom_radii [$sel_organic get radius]
	set center_organic [measure center $sel_organic]
		
	foreach coord $atom_coords {
    }
    
    set num_atom_o [llength $atom_coords]

    log_msg "The solute molecule has $num_atom_o atoms"
        
    # Calculate molecular center for radial expansion
    set molecular_center [calculate_molecular_center $atom_coords]
    log_msg "Molecular center: $molecular_center"
    
    log_msg "Generated [llength $sas_points] SAS points (direct calculation)"
	
	set atom_ses_sas_distances {}
	foreach atom $organic_atoms {
		set min_sas_dist 1e9
    
		foreach sas_pt $sas_points {
			set d [vecdist $atom $sas_pt]
			if {$d < $min_sas_dist} { set min_sas_dist $d }
		}

		lappend atom_ses_sas_distances $min_sas_dist
		
		log_msg "Atom [lsearch $organic_atoms $atom]: min_sas_dist=[format %.2f $min_sas_dist]"
	}
	log_msg "Computed SES-SAS distances for [llength $organic_atoms] atoms"
	
	# Precompute minimum SAS distance for each organic atom
	set atom_min_sas_dists {}
	foreach atom $organic_atoms {
		set min_sas_dist 1e9
		foreach sas_pt $sas_points {
			set d [vecdist $atom $sas_pt]
			if {$d < $min_sas_dist} { set min_sas_dist $d }
		}
		lappend atom_min_sas_dists $min_sas_dist
		log_msg "Atom [lsearch $organic_atoms $atom]: min_sas_dist=[format %.2f $min_sas_dist]"
	}
	
	# ==================================================================
    # Surface Creation Based on Switches
    # ==================================================================
    
    if {$visualize_surfaces == "Yes" || $save_surfaces == "Yes"} {
        log_msg "Surface processing requested: Visualize=$visualize_surfaces, Save=$save_surfaces"
		
		# ==================================================================
		# CREATE VISUALIZATION 
		# ==================================================================
        if {$visualize_surfaces == "Yes"} {
			log_msg "Creating surface visualization..."
			# Create silver transparent surface with matching radii (for visualization)
			mol new
			set surf_mol [molinfo top]
			mol rename $surf_mol "SEA (Solvent Excluded Area)"
			mol delrep 0 $surf_mol

			# Create silver spheres with proper radii (matching SES calculation)
			foreach coord $atom_coords radius $atom_radii {
				set surface_radius [expr {$radius + $probe_radius}]
				graphics $surf_mol color silver
				graphics $surf_mol material Transparent
				graphics $surf_mol sphere $coord radius $surface_radius resolution 32
			}

			# Create SES points visualization if expansion is used
			if {$expand_ses_value > 0.0} {
				mol new
				set SES_vis [molinfo top]
				mol rename $SES_vis "SES (Solvent Excluded Surface) points"
				mol delrep 0 $SES_vis
        
				molinfo $SES_vis set {center_matrix rotate_matrix scale_matrix} \
				 [molinfo $organic_mol get {center_matrix rotate_matrix scale_matrix}]
        
				# Add reference points on original surface as smaller blue spheres
				foreach pt $ses_points {
					set surface_pt [project_point_to_surface_with_expansion $pt $atom_coords $atom_radii $probe_radius 0.0]
					graphics $SES_vis color blue
					graphics $SES_vis material Glossy
					graphics $SES_vis sphere $surface_pt radius 0.08 resolution 15
				}
        
				log_msg "Added reference surface points for comparison"
			}
			
			# Create SAS points visualization
			mol new
			set SAS_vis [molinfo top]
			mol rename $SAS_vis "SAS (Solvent Accessible Surface) points"
			mol delrep 0 $SAS_vis
    
			# Align SAS molecule with organic molecule
			molinfo $SAS_vis set {center_matrix rotate_matrix scale_matrix} \
			[molinfo $organic_mol get {center_matrix rotate_matrix scale_matrix}]
    
			# Add SAS points as green spheres
			foreach pt $sas_points {
				graphics $SAS_vis color green
				graphics $SAS_vis material Transparent
				graphics $SAS_vis sphere $pt radius 0.15 resolution 15
			}
			
			log_msg "Visualization complete - Silver surface with expanded green SES points"
			log_msg "SES alignment with expansion complete!"
			log_msg "Green spheres: SES points with $expand_ses_value Angstrom expansion"
			log_msg "Silver transparent spheres: Molecular surface"
			if {$expand_ses_value > 0.0} {
				log_msg "Blue spheres: Reference points on original surface boundary"
			}
		} else {
			log_msg "Surface visualization skipped (switch set to No)"
		}
		
		# ==================================================================
		# SAVE ALL SURFACES IN XYZ FORMAT (Recommended for VMD)
		# ==================================================================
    
		if {$save_surfaces == "Yes"} {
			set xyz_file "Surfaces-$system_name.xyz"
			set xyz_handle [open $xyz_file w]
			log_msg "Saving all surfaces to $xyz_file (XYZ format)..."
			
			# Count total points
			set total_points [expr {[llength $atom_coords] + [llength $ses_points] + [llength $sas_points]}]
			puts $xyz_handle $total_points
			puts $xyz_handle "SES-SEA-SAS surfaces for $system_name"
			puts $xyz_handle "SEA: Solvent Excluded Area (molecular surface) - Silver"
			puts $xyz_handle "SES: Solvent Excluded Surface points - Blue" 
			puts $xyz_handle "SAS: Solvent Accessible Surface points - Green"
    
			# Write SEA points (molecular surface) - use 'Se' for Silver color hint
			foreach coord $atom_coords radius $atom_radii {
				set surface_radius [expr {$radius + $probe_radius}]
				puts $xyz_handle [format "Se %12.6f %12.6f %12.6f" \
					[lindex $coord 0] [lindex $coord 1] [lindex $coord 2]]
			}
    
			# Write SES points - use 'O' for Blue color hint  
			foreach pt $ses_points {
				puts $xyz_handle [format "O  %12.6f %12.6f %12.6f" \
					[lindex $pt 0] [lindex $pt 1] [lindex $pt 2]]
			}
    
			# Write SAS points - use 'S' for Green/Yellow color hint
			foreach pt $sas_points {
				puts $xyz_handle [format "S  %12.6f %12.6f %12.6f" \
					[lindex $pt 0] [lindex $pt 1] [lindex $pt 2]]
			}
    
			close $xyz_handle
			log_msg "Saved $total_points surface points to $xyz_file"
    
			# ==================================================================
			# SAVE SEPARATE FILES FOR EACH SURFACE (for compatibility)
			# ==================================================================
    
			# Save SEA only
			set sea_file "SEA-$system_name.xyz"
			set sea_handle [open $sea_file w]
			puts $sea_handle [llength $atom_coords]
			puts $sea_handle "SEA surface for $system_name"
			foreach coord $atom_coords {
				puts $sea_handle [format "Se %12.6f %12.6f %12.6f" \
					[lindex $coord 0] [lindex $coord 1] [lindex $coord 2]]
			}
			close $sea_handle
    
			# Save SES only  
			set ses_file "SES-$system_name.xyz"
			set ses_handle [open $ses_file w]
			puts $ses_handle [llength $ses_points]
			puts $ses_handle "SES surface for $system_name"
			foreach pt $ses_points {
				puts $ses_handle [format "O  %12.6f %12.6f %12.6f" \
					[lindex $pt 0] [lindex $pt 1] [lindex $pt 2]]
			}
			close $ses_handle
    
			# Save SAS only
			set sas_file "SAS-$system_name.xyz"
			set sas_handle [open $sas_file w]
			puts $sas_handle [llength $sas_points]
			puts $sas_handle "SAS surface for $system_name"
			foreach pt $sas_points {
				puts $sas_handle [format "S  %12.6f %12.6f %12.6f" \
					[lindex $pt 0] [lindex $pt 1] [lindex $pt 2]]
			}
			close $sas_handle
    
			log_msg "Saved individual surface files: $sea_file, $ses_file, $sas_file"
			log_msg "Surface PDB files saved:"
			log_msg "  SEA + SES: $ses_pdb"
			log_msg "  SAS: $sas_pdb"
		} else {
			log_msg "Surface saving skipped (switch set to No)"
		}
    }
}

# ==================================================================
# Solvent template analysis
# ==================================================================
set solvent_data {}

try_operation {
    log_msg "Analyzing solvent molecule..."
    puts "Analyzing solvent molecule..."
    foreach solvent_file $solvent_files solvent_name $available_solvents {
        mol new $solvent_file
        set solvent_mol [molinfo top]
        if {$solvent_mol == -1} {error "Solvent template load failed: $solvent_file"}
        
        set sel_solvent [atomselect $solvent_mol all]
        set center_solvent [measure center $sel_solvent]
        set solvent_coords [$sel_solvent get {x y z}]

        log_msg "Analyzing $solvent_name:"
        log_msg "  Atoms: [$sel_solvent get name]"
        puts "Analyzing $solvent_name:"
        puts "  Atoms: [$sel_solvent get name]"

        set solvent_max_radius 0
        foreach coord $solvent_coords {
            set r [veclength [vecsub $coord $center_solvent]]
            if {$r > $solvent_max_radius} {set solvent_max_radius $r}
        }
        
        $sel_solvent delete
        
        log_msg "  $solvent_name radius: [format "%.2f" $solvent_max_radius] Å"
        puts "  $solvent_name radius: [format "%.2f" $solvent_max_radius] Å"
        
		# Get solvent number and target coverage
        set solvent_num [string range $solvent_name end end]
        set target_cov_value [set actual_cov$solvent_num]
	
        # Store solvent data
        lappend solvent_data [dict create \
            file $solvent_file \
            radius $solvent_max_radius \
            mol_id $solvent_mol \
            name $solvent_name \
            target_coverage $target_cov_value]
    }
    
    # Sort solvents by radius (largest first)
    set sorted_solvents {}
	foreach solvent $solvent_data {
	    set radius [dict get $solvent radius]
		lappend sorted_solvents [list $radius $solvent]
	}
	
	# Sort by radius (largest first)
	set sorted_solvents [lsort -real -decreasing -index 0 $sorted_solvents]
	
	# Extract just the solvent data back
	set solvent_data {}
	foreach item $sorted_solvents {
        lappend solvent_data [lindex $item 1]
    }
    
    log_msg "Solvents sorted by radius (largest first):"
    foreach solvent $solvent_data {
        log_msg "[dict get $solvent name]: [format "%.2f" [dict get $solvent radius]] Å"
    }
}

# ==================================================================
# Calculate coverage radius based on largest solvent
# ==================================================================
set largest_radius 0
foreach solvent $solvent_data {
    set radius [dict get $solvent radius]
    if {$radius > $largest_radius} {set largest_radius $radius}
}
set coverage_radius [expr {$largest_radius + $probe_radius}]
log_msg "Coverage radius: [format "%.2f" $coverage_radius] Å"

# ==================================================================
# Coverage Calculation Procedure
# ==================================================================
proc calculate_coverage {solvent_name placed_positions sas_points sas_covered} {
    global solvent_coverage_radii
    set coverage_radius $solvent_coverage_radii($solvent_name)
    
    set total_points [llength $sas_points]
    set work_covered $sas_covered
    
    foreach pos $placed_positions {
        for {set i 0} {$i < $total_points} {incr i} {
            if {[lindex $work_covered $i]} continue
            set pt [lindex $sas_points $i]
            if {[vecdist $pos $pt] <= $coverage_radius} {
                lset work_covered $i 1
            }
        }
    }
    
    set total_covered [llength [lsearch -all $work_covered 1]]
    set coverage [expr {100.0 * $total_covered / $total_points}]
    return [list [format "%.1f" $coverage] $work_covered]
}

proc find_nearest_ses {pos ses_points} {
    set min_dist 1e9
    set best_index 0
    for {set i 0} {$i < [llength $ses_points]} {incr i} {
        set d [veclength [vecsub $pos [lindex $ses_points $i]]]
        if {$d < $min_dist} {
            set min_dist $d
            set best_index $i
        }
    }
    return $best_index
}

proc count_new_coverage {position solvent_name sas_points sas_covered} {
    global solvent_coverage_radii
    set coverage_radius $solvent_coverage_radii($solvent_name)
    
    set new_covered 0
    set total_points [llength $sas_points]
    
    for {set i 0} {$i < $total_points} {incr i} {
        if {[lindex $sas_covered $i]} continue
        set pt [lindex $sas_points $i]
        if {[vecdist $position $pt] <= $coverage_radius} {
            incr new_covered
        }
    }
    return $new_covered
}

# ==================================================================
# Calculate solvent-specific coverage radii
# ==================================================================
array set solvent_coverage_radii {}

foreach solvent $solvent_data {
    set solvent_name [dict get $solvent name]
    set solvent_radius [dict get $solvent radius]
    set solvent_coverage_radii($solvent_name) [expr {$solvent_radius + $probe_radius}]
    log_msg "$solvent_name coverage radius: [format "%.2f" $solvent_coverage_radii($solvent_name)] Å (molecular radius: [format "%.2f" $solvent_radius] Å)"
}

set largest_radius 0
foreach solvent $solvent_data {
    set radius [dict get $solvent radius]
    if {$radius > $largest_radius} {set largest_radius $radius}
}
set max_coverage_radius [expr {$largest_radius + $probe_radius}]
log_msg "Maximum coverage radius: [format "%.2f" $max_coverage_radius] Å"

log_msg "=================================================================="
log_msg "=================================================================="
log_msg "           This are the parameters that we will use"
log_msg "=================================================================="
log_msg "=================================================================="
log_msg "Distance between solvent molecules:                [format "%.2f" $min_atomic_distance] Å"
log_msg "Minimum gap between solvent surfaces:              [format "%.2f" $Solvent_tolerance] Å"
log_msg "SAS expansion factor:                              [format "%.2f" $expansion_sas_factor]"
log_msg "SES expansion factor:                              [format "%.2f" $expand_ses_value]"
log_msg "Compression factor:                                [format "%.2f" $probe_radius]"
log_msg "Maximum number of rotation in each trial location: [format "%.2f" $max_rotation_attempts]"
log_msg "=================================================================="
log_msg "=================================================================="

log_msg "           Trying to fill the $total_coverage % coverage"

# ==================================================================
# Density Analysis Variables
# ==================================================================
set density_update_interval 10    ;# Update density every N placements
set density_radius 8.0            ;# Radius for density calculation (Å)
set last_density_update -10       ;# Force initial update
set density_scores {}             ;# Storage for density values
set current_placement_count 0     ;# Counter for placement attempts

# ==================================================================
# Density Analysis Procedure
# ==================================================================
proc update_density_map {} {
    global placed_positions sas_points density_radius density_scores last_density_update
    global current_placement_count
    
    log_msg "Updating density map..."
    set density_scores {}
    
    # Calculate density for each SAS point
    foreach pt $sas_points {
        set count 0
        foreach solvent_pos $placed_positions {
            if {[vecdist $pt $solvent_pos] <= $density_radius} {
                incr count
            }
        }
        lappend density_scores $count
    }
    
    set last_density_update $current_placement_count
    log_msg "Density map updated ([llength $density_scores] points)"
}

# ==================================================================
# Get Low-Density Points (Bottom 30%)
# ==================================================================
proc get_low_density_points {} {
    global density_scores sas_points
    
    if {![info exists density_scores] || [llength $density_scores] == 0} {
        return $sas_points  ;# Fallback to all points
    }
    
    # Find 30th percentile threshold
    set sorted [lsort -real $density_scores]
    set n [llength $sorted]
    set idx [expr {int(0.3 * $n)}]
    if {$idx < 0} { set idx 0 }
    set threshold [lindex $sorted $idx]
    
    # Collect low-density points
    set low_points {}
    for {set i 0} {$i < $n} {incr i} {
        if {[lindex $density_scores $i] <= $threshold} {
            lappend low_points [lindex $sas_points $i]
        }
    }
    
    if {[llength $low_points] == 0} {
        return $sas_points  ;# Fallback to all points
    }
    
    return $low_points
}
# ==================================================================
# Trying to optimize the solvent molecule Orientation
# ==================================================================
proc optimize_orientation {solvent_mol organic_mol pos placed_solvent_data organic_atoms max_rotation_attempts} {
    log_msg "Solvent molecule number: [llength $placed_solvent_data]"
	log_msg "Total optimizing orientation attempts for molecule ID: $solvent_mol"

    # Validations
    if {[llength $pos] != 3} { return 0 }
    
    # Initialize empty lists if not defined
    if {![info exists placed_solvent_data]} { set placed_solvent_data {} }

    
    # Interaction parameters
    set hbond_cutoff 3.5  ;# Å for hydrogen bonds
    set vdw_cutoff 4.0    ;# Å for van der Waals interactions
    set clash_cutoff 2.0  ;# Å for atomic clashes

    # Organic interaction sites
    set org_acceptors [atomselect $organic_mol "name O or name N"]
    set org_donors [atomselect $organic_mol "name H"]

    # Current solvent interaction sites
    set solv_acceptors [atomselect $solvent_mol "name O or name N"]
    set solv_donors [atomselect $solvent_mol "name H"]
    set all_solv [atomselect $solvent_mol "all"]
    
    # Add existence checks:
    if {[$org_acceptors num] == 0} { set org_acceptors [atomselect $organic_mol "index 0"] }
    if {[$org_donors num] == 0} { set org_donors [atomselect $organic_mol "index 0"] }
    if {[$solv_acceptors num] == 0} { set solv_acceptors [atomselect $solvent_mol "index 0"] }
    if {[$solv_donors num] == 0} { set solv_donors [atomselect $solvent_mol "index 0"] }

    set best_score -9999
    set best_rot [trans]
    
	# Get atom data
    set sel_organic [atomselect $organic_mol all]
    set atom_coords [$sel_organic get {x y z}]
    set atom_radii [$sel_organic get radius]
    $sel_organic delete
	
    # Find nearest organic atom to align with
	set min_dist 1e10
    set nearest_atom_pos {}
    foreach coord $atom_coords {
        set d [veclength [vecsub $pos $coord]]
        if {$d < $min_dist} {
            set min_dist $d
            set nearest_atom_pos $coord
        }
    }
	
    set sel [atomselect $solvent_mol "all"]
	
    # Try multiple rotations with different axes
    for {set i 0} {$i < $max_rotation_attempts} {incr i} {
	
        # Reset to original position
        $sel move [trans center [measure center $sel] offset $pos]

        # Random rotation
        set axis [vecnorm [list [expr rand()-0.5] [expr rand()-0.5] [expr rand()-0.5]]]
        set angle [expr rand()*360]
        set rot [trans axis $axis $angle]
        $sel move $rot

        # Calculate score
        set score 0
        
        # Check interactions
        foreach d [$solv_donors get {x y z}] {
            foreach a [$org_acceptors get {x y z}] {
                set dist [veclength [vecsub $d $a]]
                if {[llength $d] != 3 || [llength $a] != 3} {
                    log_msg "Invalid vectors for interactions: d y a"
                }
                if {$dist < $hbond_cutoff} {
                    incr score [expr int(20*($hbond_cutoff - $dist))]
                }
            }
        }
        # Check for acceptor-donor pairs
        foreach a [$solv_acceptors get {x y z}] {
            foreach d [$org_donors get {x y z}] {
                set dist [veclength [vecsub $a $d]]
                if {[llength $a] != 3 || [llength $d] != 3} {
                    log_msg "Invalid vectors for interactions: a y d"
                }
                if {$dist < $hbond_cutoff} {
                    incr score [expr int(15*($hbond_cutoff - $dist))]
                }
            }
        }
        
		# Enhanced clash detection
        set clash_count 0
        foreach s [$all_solv get {x y z}] {
            # Check against organic atoms
            foreach o $organic_atoms {
                set dist [vecdist $s $o]
                if {$dist < 2.0} {  ;# Hard clash threshold
                    incr clash_count
                }
            }
            
            # Check against placed solvents
            foreach solvent_info $placed_solvent_data {
                if {![dict exists $solvent_info all_atoms]} continue
                set placed_atoms [dict get $solvent_info all_atoms]
                foreach p $placed_atoms {
                    set dist [vecdist $s $p]
                    if {$dist < 2.0} {  ;# Hard clash threshold
                        incr clash_count
                    }
                }
            }
        }

        # Heavy penalty for clashes
        if {$clash_count > 0} {
            set score [expr {$score - 1000 * $clash_count}]
        }
		
        # Check for van der Waals interactions
        foreach s [$all_solv get {x y z}] {
            foreach o [$org_acceptors get {x y z}] {
                set dist [veclength [vecsub $s $o]]
                if {[llength $s] != 3 || [llength $o] != 3} {
                    log_msg "Invalid vectors for interactions: s y o"
                }
                if {$dist < $vdw_cutoff && $dist >= 2.0} {
                    incr score [expr int(5*($vdw_cutoff - $dist))]
                }
            }
        }
        # Interactions with placed solvents
        foreach solvent_info $placed_solvent_data {
                set placed_acceptors [dict get $solvent_info acceptors]
                set placed_donors [dict get $solvent_info donors]
                set placed_all [dict get $solvent_info all_atoms]

            # Donor-Acceptor interactions
            foreach d [$solv_donors get {x y z}] {
                foreach a $placed_acceptors {
                    set dist [veclength [vecsub $d $a]]
                    if {[llength $d] != 3 || [llength $a] != 3} { continue }
                    set dist [veclength [vecsub $d $a]]
                    if {$dist < $hbond_cutoff} {
                        incr score [expr int(20*($hbond_cutoff - $dist))]
                    }
                }
            }
   
            # Acceptor-Donor interactions
            foreach a [$solv_acceptors get {x y z}] {
                foreach d $placed_donors {
                    if {[llength $a] != 3 || [llength $d] != 3} { continue }
                    set dist [veclength [vecsub $a $d]]
                    if {$dist < $hbond_cutoff} {
                        incr score [expr int(15*($hbond_cutoff - $dist))]
                    }
                }
            }
            foreach s [$all_solv get {x y z}] {
                foreach p $placed_all {
                    if {[llength $s] != 3 || [llength $p] != 3} { continue }
                    set dist [veclength [vecsub $s $p]]
                    if {$dist < $clash_cutoff} {
                        incr score -1000
                    } elseif {$dist < $vdw_cutoff} {
                        incr score [expr int(5*($vdw_cutoff - $dist))]
                    }
                }
            }
        }
        # Track best rotation
        if {$score > $best_score} {
            set best_score $score
            set best_rot $rot
        }
    }

    # Align solvent's dipole towards nearest organic atom
    set dir [vecnorm [vecsub $pos $nearest_atom_pos]] 
    set rot [transvec $dir]
    $sel move $rot

    $sel delete
    
    # Cleanup selections
    $org_acceptors delete
    $org_donors delete
    $solv_acceptors delete
    $solv_donors delete
    $all_solv delete
    
    log_msg "Best orientation score: $best_score"
    return $best_score
}

proc get_solvent_atom_coords {mol} {
    set sel [atomselect $mol all]
    set coords [$sel get {x y z}]
    $sel delete
    return $coords
}


proc find_perpendicular_axis {dir} {
    # Generate a random vector and compute cross product to get a perpendicular axis
    set attempts 0
    while {$attempts < 100} {
        set rand_vec [list [expr {rand()-0.5}] [expr {rand()-0.5}] [expr {rand()-0.5}]]
        set axis [veccross $dir $rand_vec]
        set len [veclength $axis]
        if {$len > 0.0001} {
            return [vecscale [expr 1.0/$len] $axis]
        }
        incr attempts
    }
    error "Failed to find perpendicular axis after 100 attempts"
}

proc get_min_distance {pos1 pos2} {
    set min_dist 1e9
    foreach c1 $pos1 {
		foreach c2 $pos2 {
			set d [veclength [vecsub $c1 $c2]]
			if {$d < $min_dist} {set min_dist $d}
		}
    }
    return $min_dist
}

proc get_min_atom_distance {coords1 coords2} {
    set min_dist 1e9
    foreach c1 $coords1 c2 $coords2 {
        set d [veclength [vecsub $c1 $c2]]
        if {$d < $min_dist} {set min_dist $d}
    }
    return $min_dist
}

proc adjust_position {new_pos new_coords existing_positions placed_solvent_data min_dist} {
    set adjustment_step 0.1
    foreach solvent_info $placed_solvent_data {
        set existing_coords [dict get $solvent_info all_atoms]
        set dist [get_min_distance $new_coords $existing_coords]
        
        while {$dist < $min_dist} {
            # Calculate direction away from existing solvent
            set dir [vecnorm [vecsub $new_pos [lindex $existing_coords 0]]]
            set new_pos [vecadd $new_pos [vecscale $adjustment_step $dir]]
            set dist [expr {$dist + $adjustment_step}]
        }
    }
    return $new_pos
}

proc get_all_solvent_atoms {} {
    global placed_solvent_data
    set all_atoms {}
    foreach solvent_info $placed_solvent_data {
        if {[dict exists $solvent_info all_atoms]} {
            lappend all_atoms [dict get $solvent_info all_atoms]
        }
    }
    return $all_atoms
}

# ==================================================================
# Procedure to clean up initial template solvent molecules
# ==================================================================
proc cleanup_initial_templates {} {
    global solvent_data
    
    log_msg "Cleaning up initial solvent template molecules..."
    
    set removed_count 0
    
    # Get the template molecule IDs from solvent_data
    foreach solvent $solvent_data {
        set template_mol_id [dict get $solvent mol_id]
        
        # Safely check if molecule exists and delete it
        if {[catch {
            set num_atoms [molinfo $template_mol_id get numatoms]
            # If we get here, the molecule exists
            log_msg "Removing template molecule ID: $template_mol_id (atoms: $num_atoms)"
            mol delete $template_mol_id
            incr removed_count
        } error_msg]} {
            # Molecule doesn't exist or error occurred - just skip it
            log_msg "Template molecule ID: $template_mol_id already deleted or doesn't exist"
        }
    }
    
    log_msg "Cleaned up $removed_count initial template molecules"
    return $removed_count
}

# ==================================================================
# Validation procedures
# ==================================================================
proc validate_final_positions {} {
    global placed_positions placed_solvent_data
    global center_organic organic_atoms organic_radii
    global sas_points Solvent_tolerance
    
    set warnings 0
    log_msg "Validating [llength $placed_positions] solvent positions"
    puts "Validating [llength $placed_positions] solvent positions"

    for {set i 0} {$i < [llength $placed_positions]} {incr i} {
        set current_pos [lindex $placed_positions $i]
        if {[llength $current_pos] != 3} {
            log_msg "ERROR: Position $i has invalid format: $current_pos"
            incr warnings
            continue
        }

        # Check solvent-solvent distances
        set current_info [lindex $placed_solvent_data $i]
        if {![dict exists $current_info all_atoms]} {
            log_msg "ERROR: Missing atom data for solvent $i"
            incr warnings
            continue
        }
        
        set current_atoms [dict get $current_info all_atoms]
        
        for {set j [expr $i+1]} {$j < [llength $placed_positions]} {incr j} {
            set other_info [lindex $placed_solvent_data $j]
            if {![dict exists $other_info all_atoms]} continue
            
            set other_atoms [dict get $other_info all_atoms]
            set min_dist 1e9
            foreach ca $current_atoms oa $other_atoms {
                if {[llength $ca] !=3 || [llength $oa] !=3} continue
                set d [veclength [vecsub $ca $oa]]
                if {$d < $min_dist} {set min_dist $d}
            }
            
            if {$min_dist < 2.0} {
                log_msg "WARNING: Solvent $i and $j have minimum distance: [format %.2f $min_dist] Å"
                incr warnings
            }
        }
    }
    
    if {$warnings > 0} {
        log_msg "Validation completed with $warnings warnings"
    } else {
        log_msg "All molecules validated successfully"
    }
}

proc finalize_solvation {} {
    global log placed_positions placed_molecules placed_solvent_data
    global solvent_files overall_coverage total_coverage
    
    # Final statistics reporting
    log_msg "Final adjustment statistics:"
    log_msg "- Remaining solvent molecules: [llength $placed_positions]"
    log_msg "- Final coverage: [format "%.1f" $overall_coverage]% (target: $total_coverage%)"
    
    # Final position update
    foreach mol_id $placed_molecules {
        set idx [lsearch $placed_molecules $mol_id]
        if {$idx >= 0} {
            set sel [atomselect $mol_id all]
            $sel set {x y z} [dict get [lindex $placed_solvent_data $idx] all_atoms]
            $sel delete
        }
    }
    
    # Final checks
    validate_final_positions
    log_msg "Final solvent placement completed with [llength $placed_positions] solvents"
    
    return [llength $placed_positions]
}

# ==================================================================
# Enhanced Distance Validation with Atom-by-Atom Checking
# ==================================================================
# Modify the procedure to accept element lists
proc validate_atomic_distances {new_coords new_elements placed_solvent_data organic_coords organic_elements} {
    global log min_atomic_distance
    
    # Van der Waals radii lookup
    array set vdw_radii {
        H 1.0 He 1.4 Li 1.82 Be 1.53 B 1.92 C 1.7 N 1.55 O 1.52 F 1.47 
		Ne 1.54 Na 2.27 Mg 1.73 Al 1.84 Si 2.10 P 1.9 S 1.8 Cl 1.75 Ar 1.88
		K 2.75 Ca 2.31 Sc 2.11 Fe 1.26 Ni 1.63 Cu 1.40 Zn 1.39 Ga 1.87 Ge 2.11 
		As 1.85 Se 1.9 Br 1.85 Kr 2.02 Ag 1.72 Cd 1.58 Sn 2.17 I 1.98 Cs 3.43 
		Pt 2.57 Au 1.66 Hg 1.55 Ti 1.96 Pb 2.02     
    }
		
    # Scaling factor for minimum distances (0.8 = 80% of sum of vdW radii)
    set scale_factor 0.7
    
    # Check against organic atoms
    foreach new_coord $new_coords new_element $new_elements {
        set new_radius $vdw_radii($new_element)
        
        foreach org_coord $organic_coords org_element $organic_elements {
            set org_radius $vdw_radii($org_element)
            set dist [vecdist $new_coord $org_coord]
            set min_allowed [expr {($new_radius + $org_radius) * $scale_factor}]
            
            if {$dist < $min_allowed} {
                log_msg "REJECT1: $new_element too close to organic $org_element ([format "%.2f" $dist] Å < [format "%.2f" $min_allowed] Å)"
                return 0
            }
        }
    }
    
    # Check against existing solvents
    foreach solvent_info $placed_solvent_data {
        if {![dict exists $solvent_info all_atoms] || ![dict exists $solvent_info all_elements]} continue
        
        set existing_atoms [dict get $solvent_info all_atoms]
        set existing_elements [dict get $solvent_info all_elements]
        
        foreach new_coord $new_coords new_element $new_elements {
            set new_radius $vdw_radii($new_element)
            
            foreach existing_coord $existing_atoms existing_element $existing_elements {
                set existing_radius $vdw_radii($existing_element)
                set dist [vecdist $new_coord $existing_coord]
                set min_allowed [expr {($new_radius + $existing_radius) * $scale_factor}]
                
                if {$dist < $min_allowed} {
                    log_msg "REJECT2: $new_element too close to solvent $existing_element ([format "%.2f" $dist] Å < [format "%.2f" $min_allowed] Å)"
                    return 0
                }
            }
        }
    }
    
    return 1
}

# ==================================================================
# Final atomic distance safety check
# ==================================================================
proc final_distance_check {new_coords placed_solvent_data organic_atoms} {
    global log
    
    # Check against all existing solvent atoms
    foreach solvent_info $placed_solvent_data {
        if {![dict exists $solvent_info all_atoms]} continue
        
        set existing_atoms [dict get $solvent_info all_atoms]
        foreach new_atom $new_coords {
            foreach existing_atom $existing_atoms {
                set dp [vecdist $new_atom $existing_atom]
				set d [expr $dp+0.02]
                if {$d < 2.2} {  ;# Final safety check - slightly more permissive than hard clash
                    log_msg "FINAL CHECK FAILED: Atom distance [format "%.2f" $d] Å < 2.2 Å"
                    return 0
                }
            }
        }
    }
    
    # Quick check against solute (optional - main check already done)
    foreach new_atom $new_coords {
        foreach org_atom $organic_atoms {
            set d [vecdist $new_atom $org_atom]
            if {$d < 2.2} {
                log_msg "FINAL CHECK FAILED: Solute distance [format "%.2f" $d] Å < 2.2 Å"
                return 0
            }
        }
    }
    
    return 1
}

# ==================================================================
# Molecule Cleanup Procedure
# ==================================================================
proc aggressive_memory_cleanup {} {
    global solvent_data placed_molecules organic_mol
    
    log_msg "Performing aggressive memory cleanup..."
    
    set all_mols [molinfo list]
    set keep_molecules {}
    
    # Always keep the organic molecule and placed molecules
    if {[info exists organic_mol] && $organic_mol != -1} {
        lappend keep_molecules $organic_mol
    }
    
    # Keep all successfully placed solvent molecules
    foreach mol_id $placed_molecules {
        if {$mol_id != -1} {
            lappend keep_molecules $mol_id
        }
    }
    
    # Delete everything else
    set deleted_count 0
    foreach mol_id $all_mols {
        if {$mol_id in $keep_molecules} continue
        
        # Check if it's a surface molecule (keep if needed)
        set mol_name [molinfo $mol_id get name]
        if {[string match "*SES*" $mol_name] || 
            [string match "*SAS*" $mol_name] || 
            [string match "*SEA*" $mol_name]} {
            continue  ;# Keep surface visualization molecules
        }
        
        # Delete the molecule
        if {[catch {mol delete $mol_id} error_msg]} {
            log_msg "WARNING: Could not delete molecule $mol_id: $error_msg"
        } else {
            incr deleted_count
        }
    }
    
    log_msg "Aggressive cleanup: deleted $deleted_count molecules, keeping [llength $keep_molecules]"
    
    # Force garbage collection
    update idletasks
    after 100
    
    return $deleted_count
}

proc cleanup_solvent_templates {} {
    global solvent_data placed_molecules
    
    log_msg "Cleaning up solvent template molecules..."
    
    # Get all current molecules
    set all_mols [molinfo list]
    set templates_to_delete {}
    
    # Identify template molecules from solvent_data
    foreach solvent $solvent_data {
        set template_mol [dict get $solvent mol_id]
        if {[lsearch $placed_molecules $template_mol] == -1} {
            lappend templates_to_delete $template_mol
        }
    }
    
    # Delete template molecules
    set deleted_count 0
    foreach mol_id $templates_to_delete {
        if {[catch {mol delete $mol_id} err]} {
            log_msg "WARNING: Could not delete template molecule $mol_id: $err"
        } else {
            incr deleted_count
        }
    }
    
    log_msg "Deleted $deleted_count solvent template molecules"
    return $deleted_count
}

# ==================================================================
# Multi-solvent placement strategy
# ==================================================================
log_msg "----------------------------------------------"
log_msg "Starting multi-solvent placement strategy..."
log_msg "----------------------------------------------"
puts "Starting multi-solvent placement strategy..."

set placed_positions {}
set placed_molecules {}
set placed_solvent_data {}

# Initialize placement counts as ARRAY
array set solvent_placement_counts {}

# Initialize placement counts
foreach solvent $solvent_data {
    set solvent_name [dict get $solvent name]
    set solvent_placement_counts($solvent_name) 0
	log_msg "Initialized placement count for $solvent_name: 0"
}

# Calculate target number of molecules for each solvent type
set total_sas_points [llength $sas_points]
set coverage_per_solvent {}

foreach solvent $solvent_data {
    set solvent_name [dict get $solvent name]
    set target_cov [dict get $solvent target_coverage]
    set target_points [expr {int($total_sas_points * $target_cov / 100.0)}]
    
    # Estimate molecules needed based on coverage radius
    set solvent_radius [dict get $solvent radius]
	set solvent_coverage_radius $solvent_coverage_radii($solvent_name)
	
    # 1. Estimate solute radius (from SAS points bounding box)
    # Get min/max coordinates of all SAS points
    set sas_min {1e9 1e9 1e9}
    set sas_max {-1e9 -1e9 -1e9}
    foreach pt $sas_points {
        for {set i 0} {$i < 3} {incr i} {
            set coord [lindex $pt $i]
            if {$coord < [lindex $sas_min $i]} { lset sas_min $i $coord }
            if {$coord > [lindex $sas_max $i]} { lset sas_max $i $coord }
        }
    }
    set sas_dims [vecsub $sas_max $sas_min]
    set avg_sas_dim [expr {([lindex $sas_dims 0] + [lindex $sas_dims 1] + [lindex $sas_dims 2]) / 3.0}]
    set solute_radius [expr {$avg_sas_dim / 2.0}]  

    log_msg "Estimated solute radius from SAS points: [format "%.1f" $solute_radius] Å"

    # 2. Calculate realistic coverage per molecule (spherical cap)
    set effective_radius [dict get $solvent radius]
    set theta [expr {asin($effective_radius / ($solute_radius + $effective_radius))}]
    set height [expr {$solute_radius * (1 - cos($theta))}]
    set cap_area [expr {2 * 3.14159 * $solute_radius * $height}]

    # 3. Calculate total solute surface area
    set total_solute_area [expr {4 * 3.14159 * $solute_radius * $solute_radius}]

    # 4. Calculate ABSOLUTE maximum molecules (100% coverage)
    set absolute_max_molecules [expr {int($total_solute_area / $cap_area * 0.75)}]  ;# 75% packing efficiency
    log_msg "Absolute maximum $solvent_name molecules (in 100% coverage): $absolute_max_molecules"

    # 5. Scale by BOTH: total_coverage AND this solvent's share
    set target_coverage_fraction [expr {$total_coverage / 100.0}]          ; # e.g., 0.85 for 85%
    set solvent_share_fraction [expr {$target_cov / 100.0}]                ; # e.g., 0.60 for 60%
    set coverage_fraction [expr {$target_coverage_fraction * $solvent_share_fraction}]
    
	set estimated_molecules [expr {max(1, int($absolute_max_molecules * $coverage_fraction))}]
	
	dict set coverage_per_solvent $solvent_name $target_cov
    dict set coverage_per_solvent ${solvent_name}_target_molecules $estimated_molecules
	
    log_msg "   Target for $solvent_name: $estimated_molecules molecules "
}

# Placement loop for each solvent type (largest radius first)
set overall_coverage 0.0
set current_solvent_index 0

# Molecule-to-Molecule Attempt Tracking
set attempts_since_last_success 0
array set molecule_attempt_log {}
log_msg "Initialized molecule-to-molecule attempt tracking"

# Initialize solvent-specific coverage tracking
array set solvent_actual_coverage {}
array set solvent_coverage_maps {}
foreach solvent $solvent_data {
    set solvent_name [dict get $solvent name]
    set solvent_actual_coverage($solvent_name) 0.0
    set solvent_coverage_maps($solvent_name) [lrepeat $total_sas_points 0]
}

while {$current_solvent_index < [llength $solvent_data]} {
    set current_solvent_info [lindex $solvent_data $current_solvent_index]
    set current_solvent_name [dict get $current_solvent_info name]
    set current_solvent_file [dict get $current_solvent_info file]
    set current_solvent_mol [dict get $current_solvent_info mol_id]
    set current_solvent_radius [dict get $current_solvent_info radius]
    set current_target_coverage [dict get $current_solvent_info target_coverage]
    
    log_msg "----------------------------------------------"
    log_msg "Placing $current_solvent_name (radius: [format "%.2f" $current_solvent_radius] Å)"
    log_msg "Target coverage: $current_target_coverage% of total surface"
    log_msg "Current overall coverage: [format "%.1f" $overall_coverage]%"
    log_msg "----------------------------------------------"
	puts	"----------------------------------------------"
    puts	"Placing $current_solvent_name (radius: [format "%.2f" $current_solvent_radius] Å)"
    puts	"Target coverage: $current_target_coverage% of total surface"
    puts	"Current overall coverage: [format "%.1f" $overall_coverage]%"
    puts	"----------------------------------------------"
    
    # Calculate current coverage for this solvent type
    set current_molecules_placed $solvent_placement_counts($current_solvent_name)
    set target_molecules [dict get $coverage_per_solvent ${current_solvent_name}_target_molecules]
    
    # Calculate what coverage this solvent should contribute
    set solvent_target_points [expr {int($total_sas_points * $current_target_coverage / 100.0)}]
	
    # Modified placement loop for current solvent type
    set consecutive_failures 0
    set placement_attempts 0
    set max_attempts_per_solvent [expr {$target_molecules * 30}]
    
	set cleanup_interval 100  ;# Cleanup every 100 placement attempts
	set last_cleanup 0
	
	log_msg "Target for $current_solvent_name: $target_molecules molecules covering $solvent_target_points SAS points"
	log_msg "     The maximum number of attempts per solvent is: $max_attempts_per_solvent"
	
    while {$consecutive_failures < $max_consecutive_failures && 
           $placement_attempts < $max_attempts_per_solvent && 
           $solvent_placement_counts($current_solvent_name) < $target_molecules} {
        
            # PERIODIC CLEANUP CHECK
		if {$placement_attempts - $last_cleanup >= $cleanup_interval} {
			set deleted [aggressive_memory_cleanup]
			set last_cleanup $placement_attempts
			log_msg "Periodic aggressive cleanup: deleted $deleted molecules, keeping only placed molecules and surfaces"
        
			# Force garbage collection
			update idletasks
		}
		
		# Load the current solvent type
        set valid 0
        set attempts 0
        while {!$valid && $attempts < 30} {
		
			incr attempts_since_last_success	
							
			set next_mol_num [expr {$solvent_placement_counts($current_solvent_name) + 1}]
			log_msg "PROGRESS: Attempting $current_solvent_name molecule #$next_mol_num... ($attempts_since_last_success attempts so far)"
				
		    if {[catch {mol new $current_solvent_file} err]} {
				log_msg "ERROR: Failed to load solvent file: $err"
				incr attempts
				incr consecutive_failures
				continue
			}
				
			set current_solvent_mol [molinfo top]
			if {$current_solvent_mol == -1} {
				log_msg "ERROR: Failed to get molecule ID"
				incr attempts
				incr consecutive_failures
				continue
			}
			
			if {[catch {set sel [atomselect $current_solvent_mol all]} err]} {
				log_msg "ERROR: Failed to create atom selection: $err"
				mol delete $current_solvent_mol
				incr attempts
				incr consecutive_failures
				continue
			}
			
            incr attempts
            incr current_placement_count
            incr placement_attempts
            
            # Update density map periodically
            if {($current_placement_count - $last_density_update) >= $density_update_interval} {
                update_density_map
            }
            
            # Choose placement strategy (70% low-density, 30% network)
            set use_low_density [expr {rand() < 0.7}]
            
            if {$use_low_density} {
                # LOW-DENSITY PLACEMENT (70% of attempts)
                set low_density_points [get_low_density_points]
                set base_point [lindex $low_density_points [expr {int(rand()*[llength $low_density_points])}]]
                
                # Apply perturbation
                set dx [expr {rand()-0.5}]
                set dy [expr {rand()-0.5}]
                set dz [expr {rand()-0.5}]
                set d [veclength [list $dx $dy $dz]]
                
                if {$d < 1e-8} {
                    set perturbation [list 0 0 0]
                } else {
                    set max_displacement 0.5
                    set r [expr {$max_displacement * rand()}]
                    set perturbation [vecscale [expr {$r/$d}] [list $dx $dy $dz]]
                }
                
                set pos [vecadd $base_point $perturbation]
                log_msg "Low-density placement attempt for solvent molecule [llength $placed_solvent_data] at [format "%.1f %.1f %.1f" [lindex $pos 0] [lindex $pos 1] [lindex $pos 2]]"

                # Validate position
                set valid_pos 1
                foreach atom $organic_atoms {
                    set min_sas_dist 1e9
                    foreach sas_point $sas_points {
                        set d [vecdist $atom $sas_point]
                        if {$d < $min_sas_dist} {
                            set min_sas_dist $d
                        }
                    }
                    set dist [veclength [vecsub $pos $atom]]
                    if {$dist < $min_sas_dist} {
                        set valid_pos 0
                        break
                    }
                }
                
                if {!$valid_pos} {
                    log_msg "Low-density placement failed position validation"
                    continue
                } 
            } else {
                # NETWORK PLACEMENT 
                if {[llength $placed_positions] >= 2} {
                    # Find the two most spaced reference solvents
                    set max_dist 0
                    set ref_indices {0 1}
                    for {set a 0} {$a < [llength $placed_positions]} {incr a} {
                        for {set b [expr $a+1]} {$b < [llength $placed_positions]} {incr b} {
                            set d [vecdist [lindex $placed_positions $a] [lindex $placed_positions $b]]
                            if {$d > $max_dist} {
                                set max_dist $d
                                set ref_indices [list $a $b]
                            }
                        }
                    }
                    set ref_pos [lindex $placed_positions [lindex $ref_indices 0]]
                } elseif {[llength $placed_positions] == 1} {
                    # Special case for first placement after initial solvent
                    set ref_pos [lindex $placed_positions 0]
                } else {
                    # Should never get here due to use_low_density check
                    set ref_pos $center_organic
                    log_msg "Warning: No reference solvents available, using molecular center"
                }
                
                # Find SAS points within target distance
                set candidate_points {}
                set min_d [expr {$target_distance - $Solvent_tolerance}]
                set max_d [expr {$target_distance + $Solvent_tolerance}]
                
                foreach pt $sas_points {
                    set d [vecdist $pt $ref_pos]
                    if {$d >= $min_d && $d <= $max_d} {
                        lappend candidate_points $pt
                    }
                }
                
                if {[llength $candidate_points] > 0} {
                    set idx [expr {int(rand()*[llength $candidate_points])}]
                    set base_point [lindex $candidate_points $idx]
                } else {
                    set dir [vecnorm [list [expr rand()-0.5] [expr rand()-0.5] [expr rand()-0.5]]]
                    set dist [expr {$target_distance + (2*rand()-1)*$Solvent_tolerance}]
                    set base_point [vecadd $ref_pos [vecscale $dist $dir]]
                    
                    set min_dist 1e10
                    foreach pt $sas_points {
                        set d [vecdist $base_point $pt]
                        if {$d < $min_dist} {
                            set min_dist $d
                            set nearest_sas $pt
                        }
                    }
                    set base_point $nearest_sas
                }
                
                # Apply perturbation and snap to nearest SAS
                set pert_x [expr {rand()*2*$Solvent_tolerance - $Solvent_tolerance}]
                set pert_y [expr {rand()*2*$Solvent_tolerance - $Solvent_tolerance}]
                set pert_z [expr {rand()*2*$Solvent_tolerance - $Solvent_tolerance}]
                set pos [vecadd $base_point [list $pert_x $pert_y $pert_z]]
                
                set min_sas_dist 1e9
                set nearest_sas_point $pos
                foreach sas_pt $sas_points {
                    set d [vecdist $pos $sas_pt]
                    if {$d < $min_sas_dist} {
                        set min_sas_dist $d
                        set nearest_sas_point $sas_pt
                    }
                }
                set pos $nearest_sas_point
                
                # Network placement validation
                set valid_pos 1
                foreach atom $organic_atoms {
                    set min_sas_dist 1e9
                    foreach sas_point $sas_points {
                        set d [vecdist $atom $sas_point]
                        if {$d < $min_sas_dist} {
                            set min_sas_dist $d
                        }
                    }
                    set dist [veclength [vecsub $pos $atom]]
                    if {$dist < $min_sas_dist} {
                        set valid_pos 0
                        break
                    }
                }
            
                set network_result [list $pos $valid_pos]
                set pos [lindex $network_result 0]
                set network_valid [lindex $network_result 1]

                if {!$network_valid} {
                    log_msg "Network placement failed for attempt $attempts"
                    continue 
                }
            } 
			
            # Additional validation for generated position
            if {[llength $pos] != 3} {
                log_msg "Invalid position generated: $pos"
                continue
            }

            # Add controlled random perturbation
            set perturbation [list \
                [expr rand()*0.5-0.25] \
                [expr rand()*0.5-0.25] \
                [expr rand()*0.5-0.25]]
            set dir [vecnorm [vecsub $pos $center_organic]]
            set dir [vecnorm [vecadd $dir $perturbation]]

            if {[llength $dir] != 3} {
                log_msg "Invalid direction after perturbation: $dir"
                continue
            }

            # Normalize and validate
            if {[llength $dir] !=3 || [veclength $dir] < 0.001} {
                set dir {1 0 0}
                log_msg "Reset invalid direction vector for $current_solvent_name"
            }

            # Add extra validation after direction reset if still invalid
            if {[llength $dir] != 3} {
                error "Fatal: Direction vector still invalid after reset: $dir"
            }
            
            # Validate position before use
            if {[llength $pos] !=3} {
                log_msg "Invalid position generated: $pos"
                continue
            }

            # Create and locate the solvent molecule
            if {[catch {set sel [atomselect $current_solvent_mol all]} err]} {
				log_msg "ERROR: Failed to create atomselect for molecule $current_solvent_mol: $err"
				log_msg "Creating new solvent molecule..."
				mol delete $current_solvent_mol
				mol new $current_solvent_file
				set current_solvent_mol [molinfo top]
				set sel [atomselect $current_solvent_mol all]
			}
			
            set current_center [measure center $sel]

            # Add vector validation
            if {[llength $current_center] !=3 || [llength $pos] !=3} {
                log_msg "Invalid coordinates: center=$current_center, pos=$pos"
                $sel delete
                mol delete $current_solvent_mol
                continue
            }
            
            # Verify $pos and $current_center vectors
            if {[llength $pos] != 3 || [llength $current_center] != 3} {
                error "Invalid vectors pos and current_center"
            }

            # Calculate move vector
            set move_vec [vecsub $pos $current_center]
            $sel moveby $move_vec
            
            if {[llength $placed_solvent_data] > 0} {
                set test_entry [lindex $placed_solvent_data 0]
                if {![dict exists $test_entry coords] || \
                    ![dict exists $test_entry acceptors]} {
                    log_msg "Malformed solvent data entry - resetting placement"
                    log_msg "Bad entry structure: $test_entry"
                    set valid 0
                    $sel delete
                    mol delete $current_solvent_mol
                    continue
                }
            }

            # Optimize orientation
            if {[catch {
                set score [optimize_orientation $current_solvent_mol $organic_mol $pos $placed_solvent_data $organic_atoms $max_rotation_attempts]
            } err]} {
                log_msg "Orientation optimization failed: $err"
                log_msg "Failure details - Pos : $pos, mol: $current_solvent_mol"
                set score -9999
                set valid 0
                $sel delete
                continue
            }
            
            # Get actual atom positions
            set new_coords [get_solvent_atom_coords $current_solvent_mol]
            set new_center [measure center $sel]
            
            # Adjust position based on atom distances
            set new_center [adjust_position $new_center $new_coords $placed_positions $placed_solvent_data 2.0]

            # Final validity check
			set valid 1

            # Get organic atom radii
            set sel_organic [atomselect $organic_mol all]
            set organic_elements [$sel_organic get element]
            $sel_organic delete
			 # Calculate proper atomic radii for organic atoms (same as solvent)
            set organic_radii {}
            foreach element $organic_elements {
                lappend organic_radii [get_vdw_radius $element]
            }

            # Get current solvent atom radii
            set current_all [atomselect $current_solvent_mol all]
            set current_radii [$current_all get radius]
            set current_elements [$current_all get element]
			
            # Calculate proper atomic radii for current solvent
            set solvent_atomic_radii {}
            foreach element $current_elements {
				lappend solvent_atomic_radii [get_vdw_radius $element]
			}

            # Enhanced distance validation using the dedicated procedure
            if {![validate_atomic_distances $new_coords $current_elements $placed_solvent_data $organic_atoms $organic_elements]} {
                set valid 0
                log_msg "Failed atomic distance validation1"
            }

            $current_all delete

            # If validation failed, skip to next attempt
            if {!$valid} {
                log_msg "Failed atomic distance validation2"
                continue
            }

            # Final safety check
            if {![final_distance_check $new_coords $placed_solvent_data $organic_atoms]} {
                log_msg "REJECTED: Failed final distance safety check"
                set valid 0
                continue
            }
            set adjustment_step 0.3  ;# Å per adjustment
            set max_adjustments 400   ;# Prevent infinite loops
            set adjustment_count 0

            while {$valid && $adjustment_count < $max_adjustments} {
                set valid 1
                set needs_adjustment 0
                set closest_conflict_atom ""
            
                # 1. Original organic distance check
                set organic_penetration 0
                foreach atom_coord $new_coords {
                    # Find closest organic atom
                    set min_org_dist 1e9
                    set closest_atom_idx -1
                    for {set k 0} {$k < [llength $organic_atoms]} {incr k} {
                        set d [vecdist $atom_coord [lindex $organic_atoms $k]]
                        if {$d < $min_org_dist} {
                            set min_org_dist $d
                            set closest_atom_idx $k
                        }
                    }
                    
                    # Get SAS distance for this organic atom
                    if {$closest_atom_idx >= 0} {
                        set min_sas_dist 1e9
                        foreach sas_pt $sas_points {
                            set d [vecdist [lindex $organic_atoms $closest_atom_idx] $sas_pt]
                            if {$d < $min_sas_dist} { set min_sas_dist $d }
                        }
            
                        # Check if we're penetrating the SAS surface
                        if {$min_org_dist < $min_sas_dist} {
                            set organic_penetration 1
                            log_msg "Organic penetration: [format "%.2f" $min_org_dist] Å < SAS dist [format "%.2f" $min_sas_dist] Å"
                            break
                        }
                    }
                }
                
                set solvent_penetration 0
                foreach solvent_info $placed_solvent_data {
                    set existing_atoms [dict get $solvent_info all_atoms]
                    set min_d [get_min_distance $new_coords $existing_atoms]
        
                    # Fixed minimum distance check (min_atomic_distance Å)
                    set min_atomic_distance2 $min_atomic_distance
                    if {$min_d < $min_atomic_distance2} {
                        set solvent_penetration 1
                        log_msg "HARD REJECT: Solvent conflict (distance: [format %.2f $min_d] Å)"
                        break
                    } 
        
                    # Keep original dynamic threshold as secondary check
                    set min_org_dist 1e9
                    set local_ses_sas_dist 2.5
                    for {set k 0} {$k < [llength $organic_atoms]} {incr k} {
                        set d [vecdist $new_center [lindex $organic_atoms $k]]
                        if {$d < $min_org_dist} {
                            set min_org_dist $d
                            set local_ses_sas_dist [lindex $atom_ses_sas_distances $k]
                        }
                    }
                    set solvent_threshold [expr {max($min_atomic_distance * 0.8, 0.4 * $local_ses_sas_dist)}]
                    if {$min_d < $solvent_threshold} {
                        set solvent_penetration 1
                        log_msg "SOFT REJECT: Solvent conflict (distance: [format %.2f $min_d] Å < threshold [format %.2f $solvent_threshold] Å)"
                        break
                    } 
                }

                # Set adjustment flag if any penetration detected
                if {$organic_penetration || $solvent_penetration} {
                    set needs_adjustment 1
                }
                
                # 2. Original atom-by-atom checks
                foreach solvent_info $placed_solvent_data {
                    if {![dict exists $solvent_info all_atoms]} continue

                    set existing_atoms [dict get $solvent_info all_atoms]
        
                    foreach new_atom $new_coords {
                        # Find closest solute atom to this solvent atom
                        set min_dist 1e9
                        set closest_atom_index -1
                        
                        for {set k 0} {$k < [llength $organic_atoms]} { incr k} {
                            set atom [lindex $organic_atoms $k]
                            set d [vecdist $new_atom $atom]

                            if {$d < $min_dist} {						
                                set min_dist $d 
                                set closest_atom_index $k	
                            }
                        }
                
                         if {$closest_atom_index >= 0} {
                            # Get SES-SAS distance for this location
                            set local_ses_sas_dist [lindex $atom_ses_sas_distances $closest_atom_index]
                
                            # Set dynamic threshold (half of SES-SAS distance)
                            set min_atomic_distance [expr {0.5 * $local_ses_sas_dist}]
                
                            foreach existing_atom $existing_atoms {
                                if {[llength $new_atom]!=3 || [llength $existing_atom]!=3} continue
                    
                                set d [veclength [vecsub $new_atom $existing_atom]]
                    
                                # Track closest conflict
                                if {$d < $min_atomic_distance && 
                                    ([llength $closest_conflict_atom] == 0 || $d < [veclength [vecsub $new_atom $closest_conflict_atom]])} {
                                    set closest_conflict_atom $existing_atom
                                }
                    
                                # Hard rejection
                                if {$d < ($min_atomic_distance * 0.7)} {
                                    log_msg "REJECTED: Atomic overlap (distance: [format "%.2f" $d] Å < [format "%.2f" [expr {$min_atomic_distance - 0.2}]] Å)"
                                    set needs_adjustment 1
                                    break
                                } 
                    
                                # Warning only
                                if {$d < ($min_atomic_distance + 0.1)} {
                                    log_msg "WARNING: Close contact (distance: [format "%.2f" $d] Å < [format "%.2f" [expr {$min_atomic_distance + 0.2}]] Å)"
                                }
                            }
                            if {$needs_adjustment} break
                        } 
                    }
                    if {$needs_adjustment} break
                } 

                if {$needs_adjustment} {
                    # Calculate adjustment direction
                    set dir_organic [vecscale -1 [vecsub $center_organic $new_center]] ;# Towards organic

                    # Handle conflict direction
                    if {[llength $closest_conflict_atom] == 2} {
                        # Use direction away from closest conflicting atom
                        set dir_conflict [vecsub $new_center $closest_conflict_atom]
                    } else {
                        # Fallback to random direction if no specific conflict atom
                        set dir_conflict [list [expr rand()-0.5] [expr rand()-0.5] [expr rand()-0.5]]
                    }
                    
                    # Normalize directions
                    set dir_organic [vecnorm $dir_organic]
                    set dir_conflict [vecnorm $dir_conflict]
                    
                    # Combine directions (20% towards organic, 80% away from conflict)
                    set combined_dir [vecadd \
                        [vecscale 0.2 $dir_organic] \
                        [vecscale 0.8 $dir_conflict] \
                    ]
                    set dir [vecnorm $combined_dir]

                    # Perform movement
                    set new_center [vecadd $new_center [vecscale $adjustment_step $dir]]
                    set move_vec [vecsub $new_center [measure center $sel]]
                    $sel moveby $move_vec
                    set new_coords [get_solvent_atom_coords $current_solvent_mol]
                    
                    # Validate new position
                    set valid_organic 1
                    foreach atom_coord $new_coords {
                        # Find closest organic atom to this solvent atom
                        set min_org_dist 1e9
                        set closest_atom_idx -1
                        for {set k 0} {$k < [llength $organic_atoms]} {incr k} {
                            set d [vecdist $atom_coord [lindex $organic_atoms $k]]
                            if {$d < $min_org_dist} {
                                set min_org_dist $d
                                set closest_atom_idx $k
                            }
                        }
                        
                        # Get SAS distance for this location
                        if {$closest_atom_idx >= 0} {
                            set min_sas_dist [lindex $atom_min_sas_dists $closest_atom_idx]
                
                            # Add small buffer (0.5Å) to prevent surface penetration
                            if {$min_org_dist < ($min_sas_dist - 0.5)} {
                                set valid_organic 0
                                log_msg "Organic penetration: [format %.2f $min_org_dist] Å < SAS dist [format %.2f $min_sas_dist] Å"
                                break
                            }
                        }
                    }
                    
                    if {!$valid_organic} {
                        set valid 0
                        log_msg "Adjustment violates organic distance"
                        break
                    }
                    
                    incr adjustment_count
                    set valid 0 
                } else {
                    break
                }
            }
            
            if {$adjustment_count >= $max_adjustments} {
                log_msg "Failed to resolve conflicts after $max_adjustments adjustments"
                set valid 0
				break
            }

            if {$valid} {
                set new_points [count_new_coverage $new_center $current_solvent_name $sas_points $sas_covered]
                if {$new_points < 5} {
                    log_msg "REJECTED: $current_solvent_name at [format %.1f,%.1f,%.1f {*}$new_center] covers only $new_points SAS points (minimum 5 required)"
                    set valid 0
                    $sel delete
                    mol delete $current_solvent_mol
                    continue
                }
            
                # Create temporary selections
                set current_acceptors [atomselect $current_solvent_mol "name O or name N"]
                set current_donors [atomselect $current_solvent_mol "name H"]
                set current_all [atomselect $current_solvent_mol all]

                # Update tracking
                lappend placed_positions $new_center
                lappend placed_molecules $current_solvent_mol
                
                # Store solvent type information
                set solvent_data_entry [dict create \
                    coords $new_coords \
                    coords_center $new_center \
                    acceptors [$current_acceptors get {x y z}] \
                    donors [$current_donors get {x y z}] \
                    all_atoms [$current_all get {x y z}] \
					all_radii $solvent_atomic_radii \
                    solvent_type $current_solvent_name \
                    solvent_radius $current_solvent_radius]
                
                lappend placed_solvent_data $solvent_data_entry

                # Update placement count for this solvent type
                incr solvent_placement_counts($current_solvent_name)
                
                # Add debug log
                log_msg "Added $current_solvent_name molecule [format "%2d" $solvent_placement_counts($current_solvent_name)] (valid dict? [dict exists [lindex $placed_solvent_data end] all_atoms])"
                
				set placed_mol_index $solvent_placement_counts($current_solvent_name)
                set log_key "$current_solvent_name-molecule_$placed_mol_index"
                set molecule_attempt_log($log_key) $attempts_since_last_success
				log_msg "SUCCESS: $current_solvent_name molecule #$placed_mol_index placed after $attempts_since_last_success attempts"
				set attempts_since_last_success 0
				
                # Cleanup selections
                $current_acceptors delete
                $current_donors delete
                $current_all delete

                set display_name [get_solvent_display_name $current_solvent_name]
				log_msg "Placed solvent molecule $display_name "
				log_msg "        Molecule [format "%2d" $solvent_placement_counts($current_solvent_name)]"
				puts "Placed $display_name "
				puts "Solvent molecule number:  [format "%2d" $solvent_placement_counts($current_solvent_name)] "

                # SNAPSHOT CODE
                set timestamp [clock format [clock seconds] -format "%d-%m-%Y -%H Hrs %M min %S sec"]
                set filename $pdb_created
        
                # Combine all molecules
                set all_mols [concat [list $organic_mol] $placed_molecules]
                set combined [::TopoTools::mergemols $all_mols]
        
                # Save full combined structure
                animate write pdb $filename $combined
                mol delete $combined

                # Combine all molecules EXCEPT index 0
                set all_mols_without0 [lrange $all_mols 1 end] ;# Remove the first element (index 0)
                if {[llength $all_mols_without0] > 0} {
                  set combined_without0 [::TopoTools::mergemols $all_mols_without0]
                  animate write pdb $solvation_sphere $combined_without0
                  mol delete $combined_without0
                } else {
                  log_msg "No molecules remaining after excluding index 0."
                  puts "No molecules remaining after excluding index 0."
                }

                log_msg "System snapshot saved to $filename"
                log_msg "Time : ${timestamp}"
                puts "Time : ${timestamp}"

                # Check if we've reached the target coverage
                if {$solvent_actual_coverage($current_solvent_name) >= $current_target_coverage} {
                    log_msg "$current_solvent_name reached its target coverage: [format "%.1f" $solvent_actual_coverage($current_solvent_name)]% (target: $current_target_coverage%)"
					puts "$current_solvent_name reached its target coverage: [format "%.1f" $solvent_actual_coverage($current_solvent_name)]% (target: $current_target_coverage%)"
                    break
                }

            }
            if {[info exists sel]} {
                catch {$sel delete}
                unset sel
            }
            
            if {!$valid && [info exists current_solvent_mol]} {
                if {[lsearch [molinfo list] $current_solvent_mol] != -1} {
                    catch {mol delete $current_solvent_mol}
                }
            }	
        }

        if {$valid} {
			set consecutive_failures 0

			# Count NEW points covered by this placement only
			set new_covered_points 0
			for {set i 0} {$i < [llength $sas_points]} {incr i} {
				if {![lindex $sas_covered $i]} {
					set pt [lindex $sas_points $i]
					if {[vecdist $new_center $pt] <= $solvent_coverage_radii($current_solvent_name)} {
						lset sas_covered $i 1
						lset solvent_coverage_maps($current_solvent_name) $i 1
						incr new_covered_points
					}
				}
			}

			set sum_covered_points [expr {$sum_covered_points + $new_covered_points}]

			# Calculate overall coverage
			set total_covered [llength [lsearch -all $sas_covered 1]]
			set overall_coverage [expr {100.0 * $total_covered / $total_sas_points}]

			# Calculate solvent-specific coverage (points covered ONLY by this solvent)
			set current_solvent_covered [llength [lsearch -all $solvent_coverage_maps($current_solvent_name) 1]]
			set solvent_actual_coverage($current_solvent_name) [expr {100.0 * $current_solvent_covered / $total_sas_points}]
			
			# Check if we've reached the target coverage for THIS solvent
			set coverage_tolerance 0.5
			if {$solvent_actual_coverage($current_solvent_name) >= [expr {$current_target_coverage - $coverage_tolerance}]} {
				log_msg "$current_solvent_name reached its target coverage: [format "%.1f" $solvent_actual_coverage($current_solvent_name)]% (target: $current_target_coverage%)"
				break
			}
			
			puts "Covered [format %.0f $sum_covered_points]/$total_sas_points SAS points ([format %.1f $overall_coverage]% total)"
			log_msg "Covered [format %.0f $sum_covered_points]/$total_sas_points SAS points ([format %.1f $overall_coverage]% total)"
			log_msg "Coverage update - $current_solvent_name: [format "%.1f" $solvent_actual_coverage($current_solvent_name)]%, Overall: [format "%.1f" $overall_coverage]%"
			log_msg "New points covered by this molecule: $new_covered_points"

		} else {
			incr consecutive_failures
		}
	}
    
    log_msg "Finished placing $current_solvent_name: $solvent_placement_counts($current_solvent_name) molecules placed"
    
    # Move to next solvent type
    incr current_solvent_index
	
	# === CLEANUP WHEN SWITCHING SOLVENTS ===
	set deleted [aggressive_memory_cleanup]
	log_msg "Switching solvents - cleaned up $deleted template molecules"
}

foreach mol $placed_molecules {
	catch {[atomselect $mol "name O or name N"] delete}
	catch {[atomselect $mol "name H"] delete}
}

# Clean up initial template solvent molecules (IDs 4 and 5)
cleanup_initial_templates

# Final inter-solvent distance validation and adjustment
log_msg "Starting final inter-solvent distance validation..."
puts "Starting final inter-solvent distance validation..."

log_msg "Final visualization cleanup - preserving surfaces..."
puts "Loading final system while preserving surfaces..."

# Get list of all current molecules
set all_mols [molinfo list]
set surfaces_to_keep {}

# Identify surface molecules by their names
foreach mol_id $all_mols {
    set mol_name [molinfo $mol_id get name]
    if {[string match "*SES*" $mol_name] || 
        [string match "*SAS*" $mol_name] || 
        [string match "*SEA*" $mol_name] || 
        [string match "*surface*" $mol_name]} {
        lappend surfaces_to_keep $mol_id
        log_msg "Preserving surface molecule: $mol_name (ID: $mol_id)"
    }
}

# Delete all NON-surface molecules
foreach mol_id $all_mols {
    if {$mol_id in $surfaces_to_keep} continue
    log_msg "Deleting system molecule ID: $mol_id"
    mol delete $mol_id
}

# Load the final saved system
mol new $pdb_created
set final_mol [molinfo top]
mol rename $final_mol "Final System - $system_name"

# Set nice visualization
mol modstyle $final_mol top "CPK"
mol modmaterial $final_mol top "Glossy"

# Reset view to see everything
display resetview

log_msg "Final system loaded successfully from $pdb_created (surfaces preserved)"
puts "Final system loaded successfully from $pdb_created (surfaces preserved)"

# Final placement statistics
log_msg "----------------------------------------------"
log_msg "Final multi-solvent placement statistics:"
puts "----------------------------------------------"
puts "Final multi-solvent placement statistics:"

foreach solvent $solvent_data {
    set solvent_name [dict get $solvent name]
    set count $solvent_placement_counts($solvent_name)
    set target_cov [dict get $solvent target_coverage]
    set radius [dict get $solvent radius]
	set actual_coverage $solvent_actual_coverage($solvent_name)
    log_msg "  $solvent_name: $count molecules = [format "%.1f" $actual_coverage]% of total (target [format "%.1f" $target_cov]%), radius: [format "%.2f" $radius] Å"
	puts "  $solvent_name: $count molecules = [format "%.1f" $actual_coverage]% of total (target [format "%.1f" $target_cov]%), radius: [format "%.2f" $radius] Å"
}
log_msg "  Total molecules placed: [llength $placed_positions]"
log_msg "  Final coverage achieved: [format "%.1f" $overall_coverage]% (target: $total_coverage%)"
log_msg "----------------------------------------------"

puts "  Total molecules placed: [llength $placed_positions]"
puts "  Final coverage achieved: [format "%.1f" $overall_coverage]% (target: $total_coverage%)"
puts "----------------------------------------------"

# Final time count
set end_time [clock seconds]
set elapsed_seconds [expr {$end_time - $start_time}]

# Format the elapsed time
set days [expr {$elapsed_seconds / 86400}]
set hours [expr {($elapsed_seconds % 86400) / 3600}]
set minutes [expr {($elapsed_seconds % 3600) / 60}]
set seconds [expr {$elapsed_seconds % 60}]

log_msg "System name: $system_name"
puts "System name: $system_name"
set time_message "The first solvation layer process took:\n"
append time_message [format "%d day%s " $days [expr {$days == 1 ? "" : "s"}]]
append time_message [format "%d hour%s " $hours [expr {$hours == 1 ? "" : "s"}]]
append time_message [format "%d minute%s " $minutes [expr {$minutes == 1 ? "" : "s"}]]
append time_message [format "%d second%s" $seconds [expr {$seconds == 1 ? "" : "s"}]]

# Write to log and console
log_msg $time_message
puts $time_message

catch {close $log}
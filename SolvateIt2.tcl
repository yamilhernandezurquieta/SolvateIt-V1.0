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
set Name "$system_name in $coverage_threshold % of ocupation"

# Initialize logging
set loop 0.0
set loop_coverage 0.0 
set sum_covered_points 0.0
set log [open "R-$system_name.log" w]
set start_time [clock seconds]
set timestamp [clock format $start_time -format "%Y-%m-%d %H:%M:%S"]
puts $log "\[$timestamp\] Solvation process started"
flush $log
set pdb_created "R-$system_name.pdb"
set solvation_sphere "RS-$system_name.pdb"

proc log_msg {msg} {
    global log
    set timestamp [clock format [clock seconds] -format "%Y-%m-%d %H:%M:%S"]
    puts $log "\[$timestamp\] $msg"
    flush $log
}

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

# Load molecules
log_msg "----------------------------------------------"
log_msg "Starting"
log_msg $Name
log_msg "----------------------------------------------"
log_msg "Loading molecules..."
puts "----------------------------------------------"
puts "Starting"
puts $Name
puts "Loading molecules..."

try_operation {
    mol new $solute_file
    set organic_mol [molinfo top]
    if {$organic_mol == -1} {error "Organic molecule load failed"}
    mol modstyle $organic_mol [molinfo top] "CPK"
    mol modmaterial $organic_mol [molinfo top] "Glossy"
}

set sel_organic [atomselect $organic_mol all]
set organic_atoms [$sel_organic get {x y z}]
# Get original atom radii (CPK) - using standard van der Waals radii
set atom_elements [$sel_organic get element]
foreach element $atom_elements {
    switch $element {
        "C" {lappend vdw_radii 1.7}
        "H" {lappend vdw_radii 1.2}
        "O" {lappend vdw_radii 1.52}
        "N" {lappend vdw_radii 1.55}
        "S" {lappend vdw_radii 1.8}
		"P" {lappend vdw_radii 1.9}
		"Mg" {lappend vdw_radii 1.73}
		"Cl" {lappend vdw_radii 1.78}
		"Se" {lappend vdw_radii 2.0}
        default {lappend vdw_radii 1.5}
    }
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
# Solvent-Excluded Surface Calculation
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
# Solvent-Accessible Surface Calculation (Direct Method)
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
        set y [expr {1.0 - 2.0*$i/($num_points-1)}]
        set r_xy [expr {$radius * sqrt(1.0 - $y*$y)}]
        set phi [expr {3.14159 * (3.0 - sqrt(5.0)) * $i}]
        
        # Add small random displacements
        set jx [expr {rand()*$jitter - $jitter/2.0}]
        set jy [expr {rand()*$jitter - $jitter/2.0}]
        set jz [expr {rand()*$jitter - $jitter/2.0}]
        
        set x [expr {$r_xy * cos($phi) + $jx}]
        set y [expr {$radius * $y + $jy}]
        set z [expr {$r_xy * sin($phi) + $jz}]
        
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
    set probe_radius 1.4 ;# Standard water probe radius (Angstroms)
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
	log_msg "Computed SES-SAS distances for [llength $organic_atoms] atoms: $atom_ses_sas_distances"
	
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
    
    # Create silver transparent surface with matching radii (unchanged)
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
    
    # Create expanded SES points visualization
    mol new
    set SAS [molinfo top]
	mol rename $SAS "SAS (Solvent Accesible Surface) points"
    mol delrep 0 $SAS
    
    # Align SES molecule with organic molecule
    molinfo $SAS set {center_matrix rotate_matrix scale_matrix} \
       [molinfo $organic_mol get {center_matrix rotate_matrix scale_matrix}]
    
    # Add expanded SES points as green spheres
    foreach pt $sas_points {
        graphics $SAS color green
        graphics $SAS material Transparent
        graphics $SAS sphere $pt radius 0.15 resolution 15
    }
    
    # Optional: Create reference points on original surface for comparison
    if {$expand_ses_value > 0.0} {
        mol new
        set SES [molinfo top]
        mol rename $SES "SES (Solvent Excluded Surface) points"
        mol delrep 0 $SES
        
        molinfo $SES set {center_matrix rotate_matrix scale_matrix} \
           [molinfo $organic_mol get {center_matrix rotate_matrix scale_matrix}]
        
        # Add reference points on original surface as smaller blue spheres
        foreach pt $ses_points {
            set surface_pt [project_point_to_surface_with_expansion $pt $atom_coords $atom_radii $probe_radius 0.0]
            graphics $SES color blue
            graphics $SES material Glossy
            graphics $SES sphere $surface_pt radius 0.08 resolution 15
        }
        
        log_msg "Added reference surface points for comparison"
    }
    
    log_msg "Visualization complete - Silver surface with expanded green SES points"
    log_msg "SES alignment with expansion complete!"
    log_msg "Green spheres: SES points with $expand_ses_value Angstrom expansion"
    log_msg "Silver transparent spheres: Molecular surface"
    if {$expand_ses_value > 0.0} {
        log_msg "Blue spheres: Reference points on original surface boundary"
    }
}

# ==================================================================
# Solvent template analysis
# ==================================================================
try_operation {
    mol new $solvent_file
    set solvent_mol [molinfo top]
    if {$solvent_mol == -1} {error "Solvent template load failed"}
}

try_operation {
    log_msg "Analyzing solvent molecule..."
    puts "Analyzing solvent molecule..."
    set sel_solvent [atomselect $solvent_mol all]
    set center_solvent [measure center $sel_solvent]
    set solvent_coords [$sel_solvent get {x y z}]

    log_msg "Each solvent molecule is form by this atoms:"
    log_msg [$sel_solvent get name]
    puts "Each solvent molecule is form by this atoms:"
    puts [$sel_solvent get name]

    set solvent_max_radius 0

    foreach coord $solvent_coords {
        set r [veclength [vecsub $coord $center_solvent]]
        if {$r > $solvent_max_radius} {set solvent_max_radius $r}
    }
    $sel_solvent delete
    log_msg "Solvent molecule radius: [format "%.2f" $solvent_max_radius] Å"
    puts "Solvent molecule radius: [format "%.2f" $solvent_max_radius] Å"
}

# ==================================================================
# Coverage Calculation Procedure
# ==================================================================
proc calculate_coverage {placed_positions sas_points sas_covered coverage_radius} {
    set total_points [llength $sas_points]
    set covered_points 0
	set work_covered $sas_covered
    
    foreach pos $placed_positions {
        for {set i 0} {$i < $total_points} {incr i} {
            if {[lindex $work_covered $i]} continue
            set pt [lindex $sas_points $i]
            if {[vecdist $pos $pt] <= $coverage_radius} {
                lset work_covered $i 1
                incr covered_points
            }
        }
    }
    
	set total_covered [llength [lsearch -all $work_covered 1]]
    set coverage [expr {100.0 * $total_covered / $total_points}]
    return [list [format "%.1f" $coverage] $work_covered $covered_points]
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

proc count_new_coverage {position sas_points sas_covered coverage_radius} {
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

set min_solvent_dist [expr {1.5 + $solvent_max_radius}]


log_msg "This are the parameters that we will use"
log_msg "Distance between solvents: [format "%.2f" $min_atomic_distance] Å"
log_msg "Minimum gap between solvent surfaces: [format "%2.f" $Solvent_tolerance] Å"
log_msg "Expansion factor for number of solvent molecules: $probed_radius"
log_msg "SAS expansion factor: $expansion_sas_factor"
log_msg "Trying to fill the $coverage_threshold % coverage"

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
    log_msg "Total optimizing orientation attempts $solvent_mol"
    puts "Total optimizing orientation attempts $solvent_mol"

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
        
        # Check for van der Waals interactions
        foreach s [$all_solv get {x y z}] {
            foreach o [$org_acceptors get {x y z}] {
                set dist [veclength [vecsub $s $o]]
                if {[llength $s] != 3 || [llength $o] != 3} {
                    log_msg "Invalid vectors for interactions: s y o"
                }
                if {$dist < $clash_cutoff} {
                    # Penalize clashes heavily
                    incr score -1000
                } elseif {$dist < $vdw_cutoff} {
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

# ==================================================================
# Main placement loop
# ==================================================================
log_msg "----------------------------------------------"
log_msg "Starting solvent placement..."
log_msg "----------------------------------------------"
puts "Starting solvent placement..."
set placed_positions {}
set placed_molecules {}
set placed_solvent_data {} 

# New SAS-based coverage calculation
set total_sas_points [llength $sas_points]
set covered_sas_points 0
set coverage_radius [expr {$solvent_max_radius + $probed_radius}]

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

proc get_nearest_atom_distance {base_point organic_atoms organic_radii probe_radius} {
    set min_dist 1e9
    set nearest_radius 0

    # Pair the coordinates with their radii
    for {set i 0} {$i < [llength $organic_atoms]} {incr i} {
        set atom [lindex $organic_atoms $i]
        set radius [lindex $organic_radii $i]
    
        set dist [vecdist $base_point $atom]
        set effective_radius [expr {$radius + $probe_radius}]  
        if {$dist < $min_dist} {
            set min_dist $dist
            set nearest_radius $effective_radius
        }
    }
    return [list $min_dist $nearest_radius]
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

proc vecmean {vectors} {
    set sum [list 0.0 0.0 0.0]
    foreach v $vectors {
        set sum [vecadd $sum $v]
    }
    return [vecscale [expr 1.0/[llength $vectors]] $sum]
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


# Enhanced validation procedure
proc validate_final_positions {} {
    global placed_positions placed_solvent_data new_coords
    global center_organic organic_atoms organic_radii
	global sas_points Solvent_tolerance
    
    set warnings 0
    log_msg "Validating [llength $placed_positions] solvent positions"
    puts "Validating [llength $placed_positions] solvent positions"

    # Pre-calculate organic atom data if not already available
    if {![info exists organic_atoms]} {
        set sel [atomselect top "all"]
        set organic_atoms [$sel get {x y z}]
        set organic_radii [$sel get radius]
        $sel delete
    }

    for {set i 0} {$i < [llength $placed_positions]} {incr i} {
        # 1. Verify position format
        set current_pos [lindex $placed_positions $i]
        if {[llength $current_pos] != 3} {
            log_msg "ERROR: Position $i has invalid format: $current_pos"
            incr warnings
            continue
        }

        # 2. Find nearest organic atom and check distance
        set min_dist 1e9
        foreach atom $organic_atoms radius $organic_radii {
            set dist [vecdist $current_pos $atom]
            if {$dist < $min_dist} {
                set min_dist $dist
            }
        }
		
	    set min_sas_dist 1e9
        foreach sas_pt $sas_points {
            set d [vecdist $current_pos $sas_pt]
            if {$d < $min_sas_dist} { set min_sas_dist $d }
        }
		
		foreach solvent_info $placed_solvent_data {
			set existing_atoms [dict get $solvent_info all_atoms]
			set d [get_min_atom_distance $new_coords $existing_atoms]
			if {$d < 2.0} {
				# log_msg "WARNING: Close solvent-solvent contact: [format %.2f $d] Å"
				incr warnings
			}
		}

        if {$min_sas_dist > $Solvent_tolerance} {
            log_msg "WARNING: Solvent $i at [format %.1f,%.1f,%.1f {*}$current_pos] is [format %.2f $min_sas_dist] Å from SAS surface (tolerance: $Solvent_tolerance Å)"
            incr warnings
        }
        
        # 3. Check internal consistency
        set entry [lindex $placed_solvent_data $i]
        if {![dict exists $entry all_atoms]} {
            log_msg "ERROR: Molecule $i has invalid data structure"
            incr warnings
        }
		
		# NEW: Check solvent-solvent distances using stored data
        set current_info [lindex $placed_solvent_data $i]
        if {![dict exists $current_info all_atoms]} {
            log_msg "ERROR: Missing atom data for solvent $i"
            incr warnings
            continue
        }
        
        set current_atoms [dict get $current_info all_atoms]
        
        # Check against all other solvents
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
        puts "Validation completed with $warnings warnings - see file .log for details"
    } else {
        log_msg "All molecules validated successfully"
        puts "All molecules validated successfully"
    }
}

proc shuffle_list {list} {
    set shuffled {}
    set n [llength $list]
    for {set i 0} {$i < $n} {incr i} {
        set j [expr {int(rand()*($n-$i)) + $i}]
        set temp [lindex $list $i]
        lset list $i [lindex $list $j]
        lset list $j $temp
    }
    return $list
}

# ==================================================================
# Final optimization and statistics reporting
# ==================================================================
proc finalize_solvation {} {
    global log placed_positions placed_molecules placed_solvent_data
    global loop solvent_file
    global target_distance Solvent_tolerance coverage_per_solvent coverage
 
    # Initialize all_atoms correctly
    set all_atoms [get_all_solvent_atoms]

    # Validate all_atoms structure
    if {![llength $all_atoms]} {
        log_msg "ERROR: all_atoms is empty!"
        return
    }

    # Final distance validation
    set valid_count 0
    set invalid_count 0

    foreach mol [molinfo list] {
        set filename [molinfo $mol get filename]
        if {[file tail $filename] eq $solvent_file} {
            mol delrep 0 $mol  ;# Delete default representation
            mol representation CPK 0.6 0.3  ;# Atom and bond radius scaling
            mol color name
            mol selection "all"
            mol material Glossy
            mol addrep $mol
            log_msg "Applied CPK (0.6) to [file tail $filename] (molid: $mol)"
        }
    }
    display update
	    
    # Final statistics reporting
    log_msg "Final adjustment statistics:"
    log_msg "- Remaining solvent molecules: [llength $placed_positions]"
    log_msg "Surface coverage of solvent molecules: $coverage%"
    
    puts "\nFinal adjustment statistics:"
    puts "- Remaining solvent molecules: [llength $placed_positions]"
    puts "Surface coverage of solvent molecules: $coverage%"
    
    # Final position update
    foreach mol_id $placed_molecules {
        set idx [lsearch $placed_molecules $mol_id]
        if {$idx >= 0} {
            set sel [atomselect $mol_id all]
            $sel set {x y z} [dict get [lindex $placed_solvent_data $idx] all_atoms]
            $sel delete
        }
    }
    
    # Final checks -------------------------------
    validate_final_positions

    log_msg "Final solvent placement completed with [llength $placed_positions] solvents"
    puts "Final solvent placement completed with [llength $placed_positions] solvents"
       
    # Visual confirmation
    display update
    animate goto [expr {[molinfo top get numframes] - 1}]

    return [llength $placed_positions]
}

# ==================================================================
# Place first solvent
# ==================================================================
log_msg "----------------------------------------------"
log_msg "Placing initial solvent..."
log_msg "----------------------------------------------"
puts "Placing initial solvent..."
set valid_first 0
set attempts_first 0

# Get the original solvent molecule
set current_solvent $solvent_mol
set sel [atomselect $current_solvent "all"]

set max_restart_attempts 10
set restart_count 0
set placement_success 0

while {$restart_count < $max_restart_attempts && !$placement_success} {
    incr restart_count
    log_msg "----------------------------------------------"
    log_msg "Attempting initial solvent placement (attempt $restart_count)"
    log_msg "----------------------------------------------"
    puts "Attempting initial solvent placement (attempt $restart_count)"
    
    set valid_first 0
    set attempts_first 0

    # Calculate SES points for the organic molecule
    set ses_points [calculate_ses $organic_mol $probe_radius $grid_spacing]

    set organic_radii [$sel_organic get radius]

    while {!$valid_first && $attempts_first < 50 && [llength $sas_points] > 0} {
        incr attempts_first
    
        # Select a random sas point of solute molecule as reference point
        set point_idx [expr {int(rand()*[llength $sas_points])}]
		set base_point [lindex $sas_points $point_idx]

		# Generate random direction
		set dx [expr {rand()-0.5}]
		set dy [expr {rand()-0.5}]
		set dz [expr {rand()-0.5}]
		set d [veclength [list $dx $dy $dz]]

		if {$d < 1e-8} {
			set perturbation [list 0 0 0]
		} else {
			# Maximum displacement = 0.5 Å
			set max_displacement 0.5
			set r [expr {$max_displacement * rand()}]
			set perturbation [vecscale [expr {$r/$d}] [list $dx $dy $dz]]
		}
		set pos [vecadd $base_point $perturbation]
		
        # Get distance to nearest organic atom
        set nearest_data [get_nearest_atom_distance $base_point $organic_atoms $organic_radii $probe_radius]
        set nearest_dist [lindex $nearest_data 0]
        set nearest_radius [lindex $nearest_data 1]


        # Move  solvent to trial position
        $sel moveby [vecinvert [vecsub $pos [measure center $sel]]]
        set valid_pos 1
        foreach atom $organic_atoms {
            set min_sas_dist 1e9
			foreach sas_pt $sas_points {
				set d [vecdist $atom $sas_pt]
				if {$d < $min_sas_dist} { set min_sas_dist $d }
			}

			# Check against SAS distance with buffer
			set nearest_sas_dist 1e9
			foreach sas_pt $sas_points {
				set d [vecdist $pos $sas_pt]
				if {$d < $nearest_sas_dist} { set nearest_sas_dist $d }
			}

			if {$nearest_sas_dist > $Solvent_tolerance} {
				set valid_pos 0
				log_msg "Position too far from SAS surface: [format %.2f $nearest_sas_dist] Å"
			}
        }

        if {$valid_pos} {

            # Optimize orientation
            set score [optimize_orientation $current_solvent $organic_mol $pos $placed_solvent_data $organic_atoms $max_rotation_attempts]

            # Get actual atom positions
            set new_coords [get_solvent_atom_coords $current_solvent]
            set new_center [measure center $sel]

            # Check validity with atom positions
            set valid 1

            foreach atom_coord $new_coords {
                set atom_data [get_nearest_atom_distance $new_center $organic_atoms $organic_radii $probe_radius]
                set atom_dist [lindex $atom_data 0]
                set atom_radius [lindex $atom_data 1]
				
		# Calculate minimum allowed distance (sum of VdW radii)
		set min_allowed [expr {$atom_radius + 1}]
				
                if {$atom_dist < $min_allowed} {
                    set valid 0
		    log_msg "REJECTED: Solute-solvent clash ([format %.2f $atom_dist] < [format %.2f $min_allowed])"
                    break
                }
            }
            if {$valid} {
                # Store template position
                set template_pos $new_center
                set template_coords $new_coords
				set new_points [count_new_coverage $new_center $sas_points $sas_covered $coverage_radius]
				if {$new_points == 0} {
					log_msg "REJECTED: First solvent covers no SAS points! Retrying..."
					set valid_first 0
					# Clean up
					$sel delete
					mol delete $current_solvent
					continue
				} else {
					set valid_first 1
				}
				if {$valid_first} {
					log_msg "Successfully placed solvent template at [format "%.1f %.1f %.1f" {*}$new_center]"
					puts "Successfully placed solvent template at [format "%.1f %.1f %.1f" {*}$new_center]"
					# Store the current solvent molecule ID
					set first_solvent $current_solvent
					set placement_success 1
					break
				} else {
					mol delete $current_solvent
					$sel delete
				}
			} else {	
            $sel moveby [vecinvert [vecsub $pos [measure center $sel]]]
			}
		}
    }
}



if {!$placement_success} {
    log_msg "ERROR: Failed to position solvent template after $max_restart_attempts attempts"
    puts "ERROR: Failed to position solvent template after $max_restart_attempts attempts"
} 

# Check if first_solvent is valid
if {[info exists first_solvent] && [molinfo $first_solvent get id] != -1} {
    set first_sel [atomselect $first_solvent all]
} else {
    log_msg "ERROR: First solvent molecule is invalid or deleted"
    puts "ERROR: First solvent molecule is invalid or deleted"
    return
}

# Store placement data for first solvent
set first_acceptors [atomselect $first_solvent "name O or name N"]
set first_donors [atomselect $first_solvent "name H"]

set first_solvent_data [dict create \
    coords $new_coords \
	coords_center $new_center \
    acceptors [$first_acceptors get {x y z}] \
    donors [$first_donors get {x y z}] \
    all_atoms [$first_sel get {x y z}]
]
lappend placed_solvent_data $first_solvent_data

# Clean up temporary selections
$first_acceptors delete
$first_donors delete

# Get data from the dictionary instead of selections
set first_solvent_data [lindex $placed_solvent_data 0]

puts "this are the solvent atoms"
puts [$first_sel get name]
log_msg "this are the solvent atoms"
log_msg [$first_sel get name]

$first_sel move [transoffset [vecsub $template_pos [measure center $first_sel]]]

set current_acceptors [atomselect $current_solvent "name O or name N"]
set current_donors [atomselect $current_solvent "name H"]

# Store final placement using dictionary data
lappend placed_positions $template_pos
lappend placed_molecules $first_solvent
lappend placed_solvent_data $first_solvent_data

log_msg "Placed first solvent at [format "%.1f %.1f %.1f" {*}$template_pos]"
puts "Placed first solvent at [format "%.1f %.1f %.1f" {*}$template_pos]"

# Initialize coverage variable
set coverage 0.0

# Cleanup
$sel delete
$first_sel delete


# Place subsequent solvents-----------------------
set consecutive_failures 0
set i 1
while {$consecutive_failures < $max_consecutive_failures && $i < $max_placement_attempts && $coverage < $coverage_threshold} {

    set valid 0
    set attempts 0
    while {!$valid && $attempts < 50} {
        incr attempts
		incr current_placement_count
		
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
            log_msg "Low-density placement attempt at [format "%.1f %.1f %.1f" [lindex $pos 0] [lindex $pos 1] [lindex $pos 2]]"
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
            # =============================================
            # NETWORK PLACEMENT (30% of attempts)
            # =============================================
		#	set ref_pos [lindex $placed_positions 0]
			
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
				puts "Network placement failed for attempt $attempts"
				continue 
			}
		} 

        # Additional validation for generated position
        if {[llength $pos] != 3} {
            log_msg "Invalid position generated: $pos"
            continue
        }

        # 2. Add controlled random perturbation
        set perturbation [list \
            [expr rand()*0.5-0.25] \
            [expr rand()*0.5-0.25] \
            [expr rand()*0.5-0.25]]
        set dir [vecnorm [vecsub $pos $center_organic]]
        set dir [vecnorm [vecadd $dir $perturbation]]

        if {[llength $dir] != 3} {
            log_msg "Invalid direction after perturbation: $dir"
            puts "Invalid direction after perturbation: $dir"
            continue
        }

        # 3. Normilize and validate
        #set dir [vecnorm $dir]
        if {[llength $dir] !=3 || [veclength $dir] < 0.001} {
            set dir {1 0 0}
            log_msg "Reset invalid direction vector for solvent $i"
            puts "Reset invalid direction vector for solvent $i"
        }

        # Add extra validation after direction reset if still invalid
        if {[llength $dir] != 3} {
            error "Fatal: Direction vector still invalid after reset: $dir"
        }
        
        # Validate position before use
        if {[llength $pos] !=3} {
            log_msg "Invalid position generated: $pos"
            puts "Invalid position generated: $pos"
            continue
        }

        # Create and locate the rest solvent molecules
        mol new $solvent_file
        set current_solvent [molinfo top]
        if {$current_solvent == -1} {
            log_msg "Failed to load solvent molecule"
            puts "Failed to load solvent molecule"
            continue
        }

        log_msg "Attempting to place solvent [llength $placed_solvent_data]"
        puts "Attempting to place solvent [llength $placed_solvent_data]"

        set sel [atomselect $current_solvent all]
        set current_center [measure center $sel]


        # Add vector validation
        if {[llength $current_center] !=3 || [llength $pos] !=3} {
            log_msg "Invalid coordinates: center=$current_center, pos=$pos"
            puts "Invalid coordinates: center=$current_center, pos=$pos"
            $sel delete
            mol delete $current_solvent
            continue
        }
        
        # verify $pos and $current_center vectors
        if {[llength $pos] != 3 || [llength $current_center] != 3} {
            error "Invalid vectors pos and current_center"
        }

        #calculate move vector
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
                mol delete $current_solvent
                continue
            }
        }

        # Optimize orientation
        if {[catch {
            set score [optimize_orientation $current_solvent $organic_mol $pos $placed_solvent_data $organic_atoms $max_rotation_attempts]
        } err]} {
            log_msg "Orientation optimization failed: $err"
            log_msg "Failure details - Pos : $pos, mol: $current_solvent"
            set score -9999
            set valid 0
            $sel delete
            continue
        }
        
        # Get actual atom positions
        set new_coords [get_solvent_atom_coords $current_solvent]
        set new_center [measure center $sel]
        
        # Adjust position based on atom distances
        set new_center [adjust_position $new_center $new_coords $placed_positions $placed_solvent_data 2.0]
        
        # Final validity check----------------------------------------------------------------------------------------
        set valid 1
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
				set min_atomic_distance2 [expr ($min_atomic_distance + 0.4)]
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
				set solvent_threshold [expr {max($min_atomic_distance, 0.5 * $local_ses_sas_dist)}]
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
							if {$d < ($min_atomic_distance - 0.1)} {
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
                # 5. Calculate adjustment direction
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

                # 6. Perform movement
                set new_center [vecadd $new_center [vecscale $adjustment_step $dir]]
                set move_vec [vecsub $new_center [measure center $sel]]
                $sel moveby $move_vec
                set new_coords [get_solvent_atom_coords $current_solvent]
                
                # 7. Validate new position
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
        }


        if {$valid} {
			set new_points [count_new_coverage $new_center $sas_points $sas_covered $coverage_radius]
			if {$new_points < 5} {
				log_msg "REJECTED: Solvent at [format %.1f,%.1f,%.1f {*}$new_center] covers only $new_points SAS points (minimum 5 required)"
				set valid 0
				$sel delete
				mol delete $current_solvent
				continue
			}
		
		
            # Create temporary selections
            set current_acceptors [atomselect $current_solvent "name O or name N"]
            set current_donors [atomselect $current_solvent "name H"]
            set current_all [atomselect $current_solvent all]

            # Update tracking
            lappend placed_positions $new_center
            lappend placed_molecules $current_solvent
            lappend placed_solvent_data [dict create \
                coords $new_coords \
                coords_center $new_center \
                acceptors [$current_acceptors get {x y z}] \
                donors [$current_donors get {x y z}] \
                all_atoms [$current_all get {x y z}]]

            # Add debug log
            log_msg "Added solvent [llength $placed_solvent_data] (valid dict? [dict exists [lindex $placed_solvent_data end] all_atoms])"
            
            # Cleanup selections
            $current_acceptors delete
            $current_donors delete
            $current_all delete

            # Update coverage
            lassign [calculate_coverage [list $new_center] $sas_points $sas_covered $coverage_radius] new_coverage sas_covered covered_points
            set coverage $new_coverage
			set sum_covered_points [expr {$sum_covered_points + $covered_points}]

            # Update coverage using spherical cap calculation

            log_msg "Placed solvent [llength $placed_solvent_data] at [format %.1f,%.1f,%.1f {*}$new_center]"
            puts "Placed solvent [llength $placed_solvent_data] at [format %.1f,%.1f,%.1f {*}$new_center]"
			log_msg "Covered $sum_covered_points/$total_sas_points SAS points ([format %.1f $coverage]%)"
			puts "Covered $sum_covered_points/$total_sas_points SAS points ([format %.1f $coverage]%)"

            # ADD THIS SNAPSHOT CODE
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
           puts "System snapshot saved to $filename"
           log_msg "Time : ${timestamp}"
           puts "Time : ${timestamp}"

            # Check if we've reached the target coverage
            if {$coverage >= $coverage_threshold} {
                log_msg "Reached target coverage of $coverage_threshold%"
                puts "Reached target coverage of $coverage_threshold%"
                break
            }

        }

        $sel delete
        if {!$valid} {mol delete $current_solvent}
    }

    if {$valid} {
        set consecutive_failures 0
        incr i
    } else {
        incr consecutive_failures
    }
    if {$coverage >= $coverage_threshold} {
        log_msg "Terminating placement - target coverage reached"
        puts "Terminating placement - target coverage reached"
        break
    }
}

foreach mol $placed_molecules {
    catch {[atomselect $mol "name O or name N"] delete}
    catch {[atomselect $mol "name H"] delete}
}

# Final inter-solvent distance validation and adjustment-----------------------------------------------
log_msg "Starting final inter-solvent distance validation..."
puts "Starting final inter-solvent distance validation..."

# Final processing and reporting
set final_count [finalize_solvation]

# Finalization
log_msg "Successfully placed $final_count solvents"
puts "Successfully placed $final_count solvents"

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
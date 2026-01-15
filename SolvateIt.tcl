# ==================================================================
# === This Program helps to form the first solvation layer of any solute ===
# ==================================================================

# ==================================================================
# PDB files of solvent and solute
set solute_file "3hidrobenc.pdb"
set solvent_file "acetona.pdb"

# ==================================================================
# Name of the outputs files
set system_name "3hidrobenc-aceto95-2"

# ==================================================================
# Parameters
set min_atomic_distance 2.6 ;# Distance between solvents (Å) (default 2.4)
set target_distance 3.3  ;# Ideal distance between centers of solvent molecules (Å) (default 2.6)
set coverage_threshold 95.0 ;# Coverege threshold
set Solvent_tolerance 0.2  ;# Minimum gap between solvent surfaces and tolerance from taget dustance (Å)
set probed_radius 1.4   ;# Expansion factor for number of solvent molecules (from 1 to 3)
set expansion_sas_factor 2.6 ;# SAS Expansion Factor
set expand_ses_value 0.6 ; # SES Expansion Factor
set max_consecutive_failures 100 ;# Stop after this many failed placement attempts
set max_placement_attempts 1500  ;# Absolute maximum number of solvents to attempt placing
set max_rotation_attempts 50 ;# Maximum number of rotation in each trial location of the solvent molecule
# ==================================================================

# ==================================================================
# Link to the main script
# ==================================================================
source Solvateit2.tcl
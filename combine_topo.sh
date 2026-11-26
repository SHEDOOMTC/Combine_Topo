#!/bin/bash

set -e

if [ $# -ne 6 ]; then
    echo "Usage:"
    echo "  $0 protein.top ligand.top protein.itp ligand.itp posre_ligand.itp LIGAND_NAME"
    exit 1
fi

PROT_TOP="$1"
LIG_TOP="$2"

PROT_ITP="$3"
LIG_ITP="$4"
POSRE_ITP="$5"

LIG="$6"

TOP_OUT="top.top"
ATOMTYPES_ITP="atomtypes.itp"

echo "======================================"
echo "Building protein-ligand topology"
echo "======================================"

########################################
# STEP 1
# Create master topology (top.top)
########################################

awk '
/^; Include forcefield parameters$/ {
    print
    getline
    print
}

/^; Include Position restraint file$/ {
    flag=1
}

flag
' "$PROT_TOP" > "$TOP_OUT"

########################################
# STEP 2
# Extract protein topology
########################################

awk '
/^; Include forcefield parameters$/ {
    getline
    next
}

/^; Include Position restraint file$/ {
    exit
}

{
    print
}
' "$PROT_TOP" > "$PROT_ITP"

########################################
# STEP 3
# Extract ligand topology
# Remove atomtypes and system sections
########################################

awk '
/^\[ *atomtypes *\]$/ {
    flag=1
    next
}

/^\[ *moleculetype *\]$/ {
    flag=0
}

!flag
' "$LIG_TOP" > tmp.itp

sed '/^\[ *system *\]/,$d' tmp.itp > "$LIG_ITP"

rm -f tmp.itp

########################################
# STEP 4
# Extract ligand atomtypes
########################################

awk '
/^\[ *atomtypes *\]$/ {
    flag=1
}

/^\[ *moleculetype *\]$/ {
    flag=0
}

flag
' "$LIG_TOP" > "$ATOMTYPES_ITP"

########################################
# STEP 5
# Insert atomtypes and protein include
########################################

awk -v prot="$PROT_ITP" '
{
    print

    if ($0 ~ /forcefield\.itp"/) {

        print ""
        print "; Include atomtypes for ligand"
        print "#include \"atomtypes.itp\""

        print ""
        print "; Include protein parameters"
        print "#include \"" prot "\""
    }
}
' "$TOP_OUT" > tmp && mv tmp "$TOP_OUT"

########################################
# STEP 6
# Insert ligand topology and posre
########################################

awk \
-v prot="$PROT_ITP" \
-v ligitp="$LIG_ITP" \
-v posre="$POSRE_ITP" '
{
    print

    if ($0 == "#include \"posre.itp\"") {

        print ""

        print "; Include ligand topology"
        print "#include \"" ligitp "\""

        print ""

        print "; Ligand position restraints"
        print "#ifdef POSRES_LIG"
        print "#include \"" posre "\""
        print "#endif"
    }
}
' "$TOP_OUT" > tmp && mv tmp "$TOP_OUT"

########################################
# STEP 7
# Rename system to Complex
########################################

awk '
/^\[ *system *\]$/ {

    print

    while (getline > 0) {

        if ($0 ~ /^[[:space:]]*$/) {
            print
            continue
        }

        print "Complex"
        break
    }

    next
}

1
' "$TOP_OUT" > tmp && mv tmp "$TOP_OUT"

########################################
# STEP 8
# Add ligand to molecules section
########################################

awk -v lig="$LIG" '
/^\[ *molecules *\]$/ {
    mol=1
}

{
    print
}

mol && /^[^;[:space:]].*[[:space:]]1$/ {

    print lig " 1"
    mol=0
}
' "$TOP_OUT" > tmp && mv tmp "$TOP_OUT"

########################################
# DONE
########################################

echo
echo "Generated files:"
echo "    $TOP_OUT"
echo "    $PROT_ITP"
echo "    $LIG_ITP"
echo "    $ATOMTYPES_ITP"
echo
echo "Using restraint file:"
echo "    $POSRE_ITP"
echo
echo "Finished successfully."

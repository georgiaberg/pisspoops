// Toilet Handle - rounded, realistic style
$fn = 128;

// --- Parameters ---
lever_length = 95;
lever_thick  = 7;    // thickness (Z)
lever_wide   = 11;   // width (Y) at base
tip_wide     = 16;   // paddle at the end

nut_od       = 26;
nut_h        = 13;
nut_sides    = 6;

shaft_d      = 11;
shaft_len    = 11;

// --- Main ---
color("Silver") toilet_handle();

module toilet_handle() {
    // Shaft (behind tank wall)
    translate([0, 0, -shaft_len])
        cylinder(h = shaft_len, d = shaft_d);

    // Hex nut collar
    cylinder(h = nut_h, d = nut_od, $fn = nut_sides);

    // Lever
    translate([0, 0, nut_h])
    rotate([0, -8, 0])
        rounded_lever();
}

module rounded_lever() {
    // Use minkowski with a sphere to round everything out
    minkowski() {
        lever_core();
        sphere(r = lever_thick / 2);
    }
}

module lever_core() {
    // A flat swept shape — hull between an ellipse at base and a disc at tip
    // We shrink the core and let minkowski puff it out
    r = lever_thick / 2;
    hull() {
        // base oval
        scale([1, lever_wide / lever_thick - 0.5, 0.1])
            cylinder(h = 0.1, r = r);

        // mid section keeps width
        translate([lever_length * 0.5, 0, 0])
        scale([1, (lever_wide / lever_thick) * 0.85, 0.1])
            cylinder(h = 0.1, r = r);

        // tip paddle — slightly wider and flat
        translate([lever_length * 0.85, 0, 0])
        scale([1, tip_wide / lever_thick, 0.1])
            cylinder(h = 0.1, r = r);

        // rounded tip end
        translate([lever_length, 0, 0])
        scale([1, (tip_wide / lever_thick) * 0.7, 0.1])
            cylinder(h = 0.1, r = r);
    }
}

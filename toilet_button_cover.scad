

button_area_w = 90;
button_area_d = 60;
// Height of the cover (mm)
box_h = 50;
// Wall thickness (mm)
wall = 3;
// Corner radius (mm)
corner_r = 4;

/* [Saw Trap Details] */
// Lip overhang beyond box (mm) — keeps it from sliding off
lip_w = 8;
// Lip thickness (mm)
lip_h = 3;

// Bolt head diameter (mm)
bolt_d = 8;
// Bolt head height (mm)  
bolt_h = 3;

// Wire hole diameter (mm)
wire_hole_d = 5;
// Number of wire holes per long side
wire_holes_per_side = 4;

// Top grate slot width (mm)
grate_slot_w = 3;
// Top grate slot spacing (mm)
grate_slot_spacing = 8;

// Hazard stripe width (mm)
stripe_w = 6;
// Hazard stripe depth (etched into surface, mm)
stripe_depth = 1;

// Rivet diameter (mm)
rivet_d = 4;
// Rivet height (mm)
rivet_h = 1.5;

// Industrial rib height (mm)
rib_h = 1;
// Industrial rib width (mm)
rib_w = 2;

// ============================================

$fn = 40;

outer_w = button_area_w + wall * 2;
outer_d = button_area_d + wall * 2;
total_lip_w = outer_w + lip_w * 2;
total_lip_d = outer_d + lip_w * 2;

module rounded_box(w, d, h, r) {
    hull() {
        for (x = [r, w - r])
            for (y = [r, d - r])
                translate([x, y, 0])
                    cylinder(h = h, r = r);
    }
}

// Main hollow box (open bottom)
module main_box() {
    difference() {
        // Outer shell
        rounded_box(outer_w, outer_d, box_h, corner_r);
        // Inner cavity
        translate([wall, wall, -1])
            rounded_box(outer_w - wall*2, outer_d - wall*2, box_h - wall + 1, max(0.5, corner_r - wall));
    }
}

// Lip / flange at the bottom
module lip() {
    translate([-lip_w, -lip_w, 0])
        difference() {
            rounded_box(total_lip_w, total_lip_d, lip_h, corner_r + lip_w);
            // Cut out the center so it's just a frame
            translate([lip_w + wall + 4, lip_w + wall + 4, -1])
                rounded_box(outer_w - wall*2 - 8, outer_d - wall*2 - 8, lip_h + 2, max(0.5, corner_r - 2));
        }
}

// Corner bolts (fake — just raised cylinders)
module corner_bolts() {
    positions = [
        [-lip_w/2, -lip_w/2],
        [outer_w + lip_w/2, -lip_w/2],
        [-lip_w/2, outer_d + lip_w/2],
        [outer_w + lip_w/2, outer_d + lip_w/2],
    ];
    for (pos = positions) {
        translate([pos[0], pos[1], lip_h]) {
            // Hex bolt head
            cylinder(h = bolt_h, d = bolt_d, $fn = 6);
        }
    }
}

// Wire holes along the sides
module wire_holes() {
    // Long sides (front and back)
    for (side = [0, 1]) {
        y_pos = side == 0 ? -0.1 : outer_d - wall + 0.1;
        for (i = [0 : wire_holes_per_side - 1]) {
            x_pos = (outer_w / (wire_holes_per_side + 1)) * (i + 1);
            translate([x_pos, y_pos, box_h * 0.4])
                rotate([-90, 0, 0])
                    cylinder(h = wall + 0.2, d = wire_hole_d);
            // Add a raised ring around each hole (grommet look)
            translate([x_pos, side == 0 ? 0 : outer_d, box_h * 0.4])
                rotate([side == 0 ? -90 : 90, 0, 0])
                    difference() {
                        cylinder(h = 1.5, d = wire_hole_d + 3);
                        translate([0, 0, -0.1])
                            cylinder(h = 1.7, d = wire_hole_d);
                    }
        }
    }

    for (side = [0, 1]) {
        x_pos = side == 0 ? -0.1 : outer_w - wall + 0.1;
        for (i = [0 : 1]) {
            y_pos = (outer_d / 3) * (i + 1);
            translate([x_pos, y_pos, box_h * 0.5])
                rotate([0, 90, 0])
                    cylinder(h = wall + 0.2, d = wire_hole_d);
            // Grommet
            translate([side == 0 ? 0 : outer_w, y_pos, box_h * 0.5])
                rotate([0, side == 0 ? -90 : 90, 0])
                    difference() {
                        cylinder(h = 1.5, d = wire_hole_d + 3);
                        translate([0, 0, -0.1])
                            cylinder(h = 1.7, d = wire_hole_d);
                    }
        }
    }
}


module top_grate() {
    num_slots = floor((outer_w - corner_r * 2 - 10) / grate_slot_spacing);
    start_x = (outer_w - (num_slots - 1) * grate_slot_spacing) / 2;

    for (i = [0 : num_slots - 1]) {
        x = start_x + i * grate_slot_spacing;
        translate([x - grate_slot_w/2, corner_r + 6, box_h - wall - 0.1])
            cube([grate_slot_w, outer_d - corner_r*2 - 12, wall + 0.2]);
    }
}


module side_ribs() {
    num_ribs = 3;
    // Front and back
    for (side = [0, 1]) {
        y_pos = side == 0 ? 0 : outer_d - rib_w;
        for (i = [0 : num_ribs - 1]) {
            x = (outer_w / (num_ribs + 1)) * (i + 1) - rib_w/2;
            translate([x, side == 0 ? -rib_h : outer_d, lip_h])
                cube([rib_w, rib_h, box_h - lip_h - 5]);
        }
    }
    // Left and right
    for (side = [0, 1]) {
        for (i = [0 : 1]) {
            y = (outer_d / 3) * (i + 1) - rib_w/2;
            translate([side == 0 ? -rib_h : outer_w, y, lip_h])
                cube([rib_h, rib_w, box_h - lip_h - 5]);
        }
    }
}

// Rivets scattered on the top surface
module top_rivets() {
    positions = [
        [corner_r + 3, corner_r + 3],
        [outer_w - corner_r - 3, corner_r + 3],
        [corner_r + 3, outer_d - corner_r - 3],
        [outer_w - corner_r - 3, outer_d - corner_r - 3],
        [outer_w/2, corner_r + 3],
        [outer_w/2, outer_d - corner_r - 3],
    ];
    for (pos = positions) {
        translate([pos[0], pos[1], box_h])
            cylinder(h = rivet_h, d = rivet_d);
    }
}


module hazard_stripes() {
    num_stripes = floor(total_lip_w / (stripe_w * 2));
    for (i = [0 : num_stripes]) {
        x = -lip_w + i * stripe_w * 2;
        // Front edge
        translate([x, -lip_w, lip_h - stripe_depth])
            rotate([0, 0, 45])
                cube([stripe_w * 0.7, stripe_w * 0.7, stripe_depth + 0.1]);
        // Back edge
        translate([x, outer_d + lip_w - stripe_w, lip_h - stripe_depth])
            rotate([0, 0, 45])
                cube([stripe_w * 0.7, stripe_w * 0.7, stripe_depth + 0.1]);
    }
}


module top_sensor_ring() {
    translate([outer_w/2, outer_d/2, box_h]) {
        difference() {
            cylinder(h = 2, d = 30);
            translate([0, 0, -0.1])
                cylinder(h = 2.2, d = 24);
        }
        // Inner dot
        cylinder(h = 1.5, d = 6);
    }
}


module front_label() {
    translate([outer_w/2, -0.1, box_h * 0.75])
        rotate([90, 0, 0])
            linear_extrude(height = 1.5)
                text("PISS POOPS", size = 7, halign = "center", valign = "center", font = "Liberation Mono:style=Bold");
     translate([outer_w/2, -0.1, box_h * 0.25])
        rotate([90, 0, 0])
            linear_extrude(height = 1.5)
                text("I want to play a game", size = 2, halign = "center", valign = "center", font = "Liberation Mono:style=Bold");
}

module inner_label() {
    translate([50, 60, box_h - 5])
        rotate([180, 0, 180])
            linear_extrude(height = 1.5)
                text("GOTCHA!!", size = 7, halign = "center", valign = "center", font = "Liberation Mono:style=Bold");
}

// Two large side holes — look like they could hold pipes or rods
module pipe_holes() {
    // Left side
    translate([-0.1, outer_d/2, box_h * 0.7])
        rotate([0, 90, 0])
            cylinder(h = wall + 0.2, d = 10);
    // Right side
    translate([outer_w - wall - 0.1, outer_d/2, box_h * 0.7])
        rotate([0, 90, 0])
            cylinder(h = wall + 0.2, d = 10);
}

// ============================================
// ASSEMBLY
// ============================================

module toilet_cover() {
    difference() {
        union() {
            main_box();
            lip();
            corner_bolts();
            side_ribs();
            top_rivets();
            top_sensor_ring();
            front_label();
            inner_label();
        }
        wire_holes();    // Subtract the through-holes (grommets are added separately)
        top_grate();
        hazard_stripes();
        pipe_holes();
    }
    // Add wire hole grommets (these are additive)
    wire_hole_grommets();
}

module wire_hole_grommets() {
    // Long sides
    for (side = [0, 1]) {
        for (i = [0 : wire_holes_per_side - 1]) {
            x_pos = (outer_w / (wire_holes_per_side + 1)) * (i + 1);
            translate([x_pos, side == 0 ? 0 : outer_d, box_h * 0.4])
                rotate([side == 0 ? -90 : 90, 0, 0])
                    difference() {
                        cylinder(h = 1.5, d = wire_hole_d + 3);
                        translate([0, 0, -0.1])
                            cylinder(h = 1.7, d = wire_hole_d);
                    }
        }
    }
    // Short sides
    for (side = [0, 1]) {
        for (i = [0 : 1]) {
            y_pos = (outer_d / 3) * (i + 1);
            translate([side == 0 ? 0 : outer_w, y_pos, box_h * 0.5])
                rotate([0, side == 0 ? -90 : 90, 0])
                    difference() {
                        cylinder(h = 1.5, d = wire_hole_d + 3);
                        translate([0, 0, -0.1])
                            cylinder(h = 1.7, d = wire_hole_d);
                    }
        }
    }
}

// Render it
toilet_cover();

// ============================================
// PRINT ORIENTATION NOTE:
// Print UPSIDE DOWN (opening facing up) for
// best quality on the top surface details.
// No supports needed.
// ============================================

#pragma once
// Shamz: transparent Aura Farm flower symbol as a mesh (menu marks, splash).
#include "brand_art.h"
#include "../ui2/aura_mask.h"
namespace ui {
inline void addAuraMark(brandart::Mesh &mesh, float x, float y, float size, palette::Rgba c) {
    const float s = size / ui2::aura::W;
    for (int row = 0; row < ui2::aura::H; row++) {
        int col = 0;
        while (col < ui2::aura::W) {
            if (ui2::aura::rows[row][col] != '1') { col++; continue; }
            int x0 = col;
            while (col < ui2::aura::W && ui2::aura::rows[row][col] == '1') col++;
            brandart::addRect(mesh, x + x0 * s, y + row * s, (col - x0) * s, s, c, c);
        }
    }
}
}

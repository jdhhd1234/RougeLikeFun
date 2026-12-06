#include "world_rules.hpp"
#include <algorithm>

namespace world_rules {
namespace {

enum Feature { none, oil, brazier, spikes, shrine };

int64_t floor_div(int64_t value, int divisor) {
    const auto remainder = value % divisor;
    return value / divisor - (remainder < 0);
}

uint32_t mix(uint32_t value) {
    value ^= value >> 16;
    value *= 0x7feb352du;
    value ^= value >> 15;
    value *= 0x846ca68bu;
    return value ^ (value >> 16);
}

uint32_t hash(int64_t seed, int64_t x, int64_t y) {
    return mix(uint32_t(seed) ^ mix(uint32_t(x) + 0x9e3779b9u) ^ mix(uint32_t(y) + 0x41c64e6du));
}

}

int64_t cell_data(int64_t seed, int64_t stage, int64_t x, int64_t y) {
    const auto chunk_x = floor_div(x, chunk_cells);
    const auto chunk_y = floor_div(y, chunk_cells);
    const auto local_x = (x % chunk_cells + chunk_cells) % chunk_cells;
    const auto local_y = (y % chunk_cells + chunk_cells) % chunk_cells;
    const bool catacombs = stage == 1;
    const bool corridor = local_x == 11 || local_x == 12 || local_y == 11 || local_y == 12;
    const auto grain = hash(seed ^ stage, x, y);
    int floor = 0;
    if (catacombs) {
        if (corridor || grain % 100 < 28) {
            floor = 1;
        }
    } else if (corridor) {
        floor = 2;
    } else if (grain % 100 < 44) {
        floor = 1;
    }

    int wall = -1;
    Feature feature = none;
    // Four quadrants per chunk. Empty borders and a cross-shaped lane join adjacent chunks.
    if (local_x >= 2 && local_x <= 21 && local_y >= 2 && local_y <= 21 && !corridor) {
        const bool right = local_x >= 13;
        const bool bottom = local_y >= 13;
        const auto layout = hash(seed ^ (stage + 17), chunk_x * 2 + right, chunk_y * 2 + bottom);
        int origin_x = 2;
        int origin_y = 2;
        if (right) {
            origin_x = 13;
        }
        if (bottom) {
            origin_y = 13;
        }
        const int obstacle_x = origin_x + 1 + int(layout % 4);
        const int obstacle_y = origin_y + 1 + int((layout >> 4) % 4);
        const bool horizontal = (layout & 256u) != 0;
        auto along = local_x - obstacle_x;
        auto across = local_y - obstacle_y;
        if (!horizontal) {
            std::swap(along, across);
        }
        int wall_length = 1;
        if (catacombs) {
            wall_length += int((layout >> 9) % 2);
        }
        if (across == 0 && along >= 0 && along <= wall_length) {
            if (catacombs) {
                wall = 2;
                if (along == 0 && (layout & 1024u)) {
                    wall = 3;
                }
            } else {
                wall = 6;
                if (along == 0) {
                    wall += 2 * int((layout >> 11) % 2);
                }
            }
        }
        const int feature_x = origin_x + 6 + int((layout >> 12) & 1u);
        const int feature_y = origin_y + 6 + int((layout >> 13) & 1u);
        if (wall < 0 && local_x == feature_x && local_y == feature_y) {
            if (right == bottom) {
                feature = brazier;
                if (catacombs) {
                    feature = shrine;
                }
            } else {
                feature = oil;
                if (catacombs) {
                    feature = spikes;
                }
            }
        }
    }
    return floor | ((wall + 1) << 2) | (feature << 6);
}

int64_t spawn_count(int64_t level, int64_t base, int64_t active) {
    if (active >= enemy_limit) {
        return 0;
    }
    if (active < 0) {
        active = 0;
    }
    // At level 50 the quadratic term alone exceeds every possible free slot.
    level = std::clamp<int64_t>(level, 1, 50);
    base = std::clamp<int64_t>(base, 0, enemy_limit);
    const auto requested = base + (level * level - 1) / 16;
    const auto available = enemy_limit - active;
    return std::min(requested, available);
}

int64_t spawn_kind(int64_t seconds, int64_t roll) {
    if (seconds > 175 && roll < 100) {
        return 3;
    }
    if (seconds > 115 && roll < 220) {
        return 2;
    }
    if (seconds > 40 && roll < 370) {
        return 1;
    }
    return 0;
}

}

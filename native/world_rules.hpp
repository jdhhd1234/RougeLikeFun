#pragma once

#include <stdint.h>

namespace world_rules {

constexpr int chunk_cells = 24;
constexpr int enemy_limit = 150;

int64_t cell_data(int64_t seed, int64_t stage, int64_t x, int64_t y);
int64_t spawn_count(int64_t level, int64_t base, int64_t active);
int64_t spawn_kind(int64_t seconds, int64_t roll);

}

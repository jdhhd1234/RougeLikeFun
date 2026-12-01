# 《잿빛 성전의 생존자들》 픽셀 아트 에셋 명세 (Aseprite MCP 제작)

모든 에셋은 Aseprite MCP를 사용해 중세 다크 판타지 통일 팔레트와 좌상단(Top-Left) 광원 기준으로 제작 및 검증(`lint_sprite`, `get_color_stats`, `compare_frames`, `view_sprite`)되었습니다.

---

## 1. 플레이어블 캐릭터 3종 (`assets/sprites/characters/`, `24x24` px, 2프레임 Idle 호흡 루프)

| 캐릭터 | Aseprite 원본 | 단일 PNG | 스프라이트시트 (`48x24`) | GIF 프리뷰 |
|:---|:---|:---|:---|:---|
| **철벽의 성기사 가웨인** | `paladin_gawain.aseprite` | `paladin_gawain.png` | `paladin_gawain_sheet.png` | `paladin_gawain_idle.gif` |
| **역병 의사 크로우** | `plague_crow.aseprite` | `plague_crow.png` | `plague_crow_sheet.png` | `plague_crow_idle.gif` |
| **왕실 석궁 사수 아리아** | `arbalist_aria.aseprite` | `arbalist_aria.png` | `arbalist_aria_sheet.png` | `arbalist_aria_idle.gif` |

---

## 2. 중세 좀비 & 스테이지 보스 (`assets/sprites/enemies/`, 2프레임 Idle 루프)

| 몬스터 구분 | 크기 | Aseprite 원본 | 단일 PNG | 스프라이트시트 | GIF 프리뷰 |
|:---|:---:|:---|:---|:---|:---|
| **감염된 농노 좀비** (맵 1) | `24x24` | `zombie_peasant.aseprite` | `zombie_peasant.png` | `zombie_peasant_sheet.png` | `zombie_peasant_idle.gif` |
| **부패한 수도사 망자** (맵 2) | `24x24` | `zombie_monk.aseprite` | `zombie_monk.png` | `zombie_monk_sheet.png` | `zombie_monk_idle.gif` |
| **보스 1: 도살자 영주 발타자르** | `32x32` | `boss_butcher.aseprite` | `boss_butcher.png` | `boss_butcher_sheet.png` | `boss_butcher_idle.gif` |
| **보스 2: 타락한 대주교 말라카이** | `32x32` | `boss_archbishop.aseprite` | `boss_archbishop.png` | `boss_archbishop_sheet.png` | `boss_archbishop_idle.gif` |

---

## 3. 스킬 10종 아이콘 & 이펙트 (`assets/sprites/skills/`, 각 `16x16` px)

통합 아틀라스 시트: **`skills_atlas.aseprite` / `skills_atlas.png` (`80x32` px, 5열 × 2행, Slice 메타데이터 포함)**

| 번호 | 스킬명 | 파일명 (`.aseprite` / `.png`) | 아틀라스 Slice 영역 (`x, y, w, h`) |
|:---:|:---|:---|:---:|
| 1 | 축성된 철퇴 (Sacred Mace) | `skill_01_sacred_mace` | `0, 0, 16, 16` |
| 2 | 관통 강철 볼트 (Piercing Steel Bolt) | `skill_02_steel_bolt` | `16, 0, 16, 16` |
| 3 | 연금술 화염병 (Alchemist's Fire Flask) | `skill_03_fire_flask` | `32, 0, 16, 16` |
| 4 | 회전 단두대 도끼 (Spinning Guillotine Axe) | `skill_04_guillotine_axe` | `48, 0, 16, 16` |
| 5 | 성수 세례 (Holy Water Baptism) | `skill_05_holy_water` | `64, 0, 16, 16` |
| 6 | 강철 마름쇠 살포 (Iron Caltrops) | `skill_06_iron_caltrops` | `0, 16, 16, 16` |
| 7 | 이단심문관의 쇠사슬 (Inquisitor's Chain) | `skill_07_inquisitor_chain` | `16, 16, 16, 16` |
| 8 | 역병 향로 (Plague Thurible) | `skill_08_plague_thurible` | `32, 16, 16, 16` |
| 9 | 성전사의 돌격 방패 (Crusader's Shield Charge) | `skill_09_shield_charge` | `48, 16, 16, 16` |
| 10 | 대성당의 심판 종소리 (Cathedral Bell) | `skill_10_cathedral_bell` | `64, 16, 16, 16` |

---

## 4. 맵 2종 타일셋 및 환경 기믹 (`assets/sprites/maps/`, 각 `64x32` px, `16x16` 타일 8종 구성)

### ① 맵 1: 역병에 잠긴 성채 외곽 (`map_01_castle_outskirts.aseprite` / `.png`)
- `(0, 0)` `mud_floor`: 비 내리는 진흙 들판 바닥
- `(16, 0)` `grass_floor`: 어두운 들풀 & 진흙 바닥
- `(32, 0)` `cobble_road`: 부서진 성채 돌길 바닥
- `(48, 0)` `oil_puddle`: **[환경 기믹 1]** 검은 타르 기름 웅덩이
- `(0, 16)` `oil_puddle_burning`: **[환경 기믹 1 발동]** 화염 스킬에 점화된 기름 웅덩이
- `(16, 16)` `sacred_brazier`: **[환경 기믹 2]** 성화 화로 (파괴 시 회복/금화 & 주변 조명)
- `(32, 16)` `wood_barricade`: 나무 바리케이드 장애물
- `(48, 16)` `loot_drops`: 영혼석(경험치) & 금화 주머니 드랍 아이템

### ② 맵 2: 지하 대성당 납골당 (`map_02_catacombs.aseprite` / `.png`)
- `(0, 0)` `catacomb_slab`: 지하 납골당 석재 바닥 타일
- `(16, 0)` `runic_floor`: 핏빛 룬 문양 대성당 바닥 타일
- `(32, 0)` `skull_crypt_wall`: 해골 장식 납골당 벽면 타일
- `(48, 0)` `stone_pillar`: 대성당 석조 기둥 장애물
- `(0, 16)` `spike_trap_idle`: **[환경 기믹 1 대기]** 고대 가시 함정 바닥 (붉은 경고 구멍)
- `(16, 16)` `spike_trap_active`: **[환경 기믹 1 발동]** 고대 가시 함정 바닥 (피 묻은 강철 가시 돌출)
- `(32, 16)` `relic_shrine`: **[환경 기믹 2]** 성유물의 성소 석상
- `(48, 16)` `relic_chest`: 성유물 보물상자 (스킬 레벨업/각성 보상)

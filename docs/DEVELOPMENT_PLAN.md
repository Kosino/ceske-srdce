# Plán vývoje

## Fáze 0: Příprava
- Godot 4 projekt
- Autoloady
- Debug panel
- Git

## Fáze 1: Core prototyp (cíl: hratelná smyčka)
1. GameManager + resources
2. Vesničan + gathering loop
3. BuildingPlacer + stavění
4. Produkce jednotek
5. Combat (HP, útok, smrt)
6. Selection + CommandPanel
7. Jednoduchá AI + Victory

## Fáze 2: Systémy
- Věky ✅
- Civilizace a bonusy ✅ (Schváleno 2026-11-22; unikátní jednotky data-only)
- Formace ✅ (Schváleno spacing; řada / rozptyl / box; řada ⊥ pochod)
- Lepší AI ✅ (Husité economy + vlny; Schváleno CS Designer wave size/interval)

## Fáze 3: Hratelnost & UI ✅
- AoE-like bottom HUD (resources top; command panel bottom-left; selection info center; minimap bottom-right) ✅
- DebugPanel F3 only ✅
- Victory/Defeat (enemy Radnice + all units destroyed) ✅
- Main menu civ pick (player + AI) ✅
- WASD/edge camera + zoom + minimap interaction ✅

## Fáze 4: Obsah
- Gold/stone mines + seeded map + Mining Camp / Pila ✅
- Blacksmith techs (infantry attack/armor) ✅
- Stable + cavalry ✅
- Castle + unique civ units ✅
- Walls/towers ✅
- Age 4 buildings (Univerzita + Obléhací dílna) ✅
- Monk ✅
- Age-4 siege (Beranidlo + Trebuchet) ✅

## Fáze 5: Polish
- Sounds ✅
- Balance via AI vs AI headless sim (`--sim` → `docs/balance/report.md`) ✅
- Windows export ✅
- End-of-game stats (T-47, AoE II-like) ✅ merged `4f4f047` (#59)
- Pause + game speed (T-48, Esc/P + 1×/1.5×/2×) ✅

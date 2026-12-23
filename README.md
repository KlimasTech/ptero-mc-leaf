# ptero-mc-leaf

Egg Pterodactyla „Minecraft Leaf": serwer Minecraft Java na silniku [Leaf](https://github.com/Winds-Studio/Leaf) (fork Papera nastawiony na wydajność, zgodny z pluginami Spigot i Paper). Obraz zawiera dwa środowiska Javy (Temurin 21 i 25) i sam dobiera właściwe do wersji Minecrafta. Działa jako uid 988 z systemem plików root tylko do odczytu, tak jak wymaga tego Wings.

## Szybki start

1. W panelu zaimportuj `egg-mc-leaf.json` (Admin → Eggs → Import). Obraz `ghcr.io/klimastech/ptero-mc-leaf:latest` pobierze Wings przy starcie serwera.
2. Utwórz serwer z tym eggiem i jedną alokacją (port Minecrafta). Ustaw limit pamięci, np. 4096 MB.
3. Uruchom serwer. Przy pierwszym starcie pobierze się Leaf, a panel zapyta o akceptację EULA Minecrafta (okno w konsoli).
4. Po `Done (...)! For help, type "help"` serwer jest gotowy.

## Jak to działa

- **Leaf** jest pobierany z [GitHub Releases](https://github.com/Winds-Studio/Leaf/releases) przy starcie, z weryfikacją SHA-256 (z metadanych GitHuba). Poprzedni plik zostaje jako `server.jar.prev`.
- **Wersja Javy**: Minecraft 26.x = Java 25, starsze (1.21.x) = Java 21. Zmienna `JAVA_VERSION` pozwala to wymusić.
- **Pamięć**: heap = `MEMORY_PERCENT` % limitu serwera, ale nie więcej niż limit minus 512 MB. Flagi JVM to zestaw Aikara z modułem `jdk.incubator.vector`.
- **Port**: `server-port` ustawia Wings na port alokacji.

## Zmienne

| Zmienna | Opis |
|---|---|
| `MC_VERSION` | `latest` lub konkretna wersja (1.21.8, 1.21.11, 26.1.2, 26.2, 26.3) |
| `LEAF_AUTO_UPDATE` | `1` = aktualizuj do najnowszego buildu przy starcie |
| `JAVA_VERSION` | `auto`, `21` lub `25` |
| `MEMORY_PERCENT` | procent limitu pamięci na heap |
| `JVM_EXTRA_ARGS` | dodatkowe argumenty JVM |
| `GITHUB_TOKEN` | opcjonalny token, gdy GitHub API ogranicza zapytania |

## Aktualizacje obrazu

Workflow przebudowuje obraz co poniedziałek (bez cache, z `--pull`): świeży Ubuntu 24.04 i Temurin. Tagi: `latest` i `RRRRMMDD`. Sam Leaf nie jest częścią obrazu, tylko pobiera się przy starcie serwera.

## Licencja

MIT.

## Wariant Bedrock

`egg-bedrock.json` – osobne jajko „Minecraft Bedrock” (oficjalny Bedrock Dedicated Server, obraz `ghcr.io/parkervcp/yolks:debian`, pobieranie serwera przy instalacji). Używa transportu NetherNet wymaganego przez klientów 1.26.60+: sygnalizacja TCP i gra UDP na tym samym porcie głównej alokacji, publiczny IP wykrywany przy starcie (lub zmienna `PUBLIC_IP`). Domyślnie `allow-list=false`.

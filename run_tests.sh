#!/usr/bin/env bash
# Lance tous les tests en headless (ADR-0009). GODOT peut être surchargé par l'environnement.
# Échoue si un test échoue OU si une erreur de script survient pendant l'exécution
# (GDScript n'a pas d'exceptions : une erreur d'exécution ne fait pas échouer le test toute seule).
GODOT="${GODOT:-/c/Users/frlud/Documents/Création de jeux/Godot 4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")"
"$GODOT" --headless --path . --import > /dev/null 2>&1
out="$("$GODOT" --headless --path . -s res://tests/run_tests.gd 2>&1)"
code=$?
echo "$out" | grep -E "^(PASS|FAIL|SCRIPT ERROR|ERROR|Parse Error|[0-9]+ réussis)|^\s+at: "
if echo "$out" | grep -qE "SCRIPT ERROR|Parse Error"; then
	echo "Erreurs de script détectées : échec."
	exit 1
fi
exit $code

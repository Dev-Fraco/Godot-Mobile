#!/usr/bin/env bash
# Suíte do Comboio Fantasma: roda todos os testes headless (SceneTree) e o teste de rede com três processos.
# Uso: GODOT=/caminho/do/godot bash tests/comboio_suite.sh [pasta_de_logs]
# Cada teste roda num processo próprio. Passa só se todos saírem com 0 e não houver "SCRIPT ERROR" ou "Parse Error".
set -u
PROJETO="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
LOGS="${1:-$PROJETO/build/comboio_logs}"
mkdir -p "$LOGS"
rm -f "$LOGS"/*.log

TESTES=(
	comboio_terreno_test
	comboio_cenario_test
	comboio_estrada_test
	comboio_veiculo_test
	comboio_drone_test
	comboio_drone_controle_test
	comboio_partida_test
	comboio_qualidade_test
	comboio_graficos_test
	comboio_hud_test
	comboio_jogo_test
	player_movimento_test
	comboio_vegetacao_realista_test
	comboio_fpv_test
	comboio_trincheira_test
	comboio_carro_rapido_test
	comboio_bots_test
	comboio_abate_replay_test
)

FALHAS=0
for t in "${TESTES[@]}"; do
	timeout 300 "$GODOT" --headless --path "$PROJETO" -s "res://tests/$t.gd" > "$LOGS/$t.log" 2>&1
	rc=$?
	resumo=$(grep -E "^(OK|FALHA)|TODOS|FALHAS" "$LOGS/$t.log" | grep -c "^FALHA\|^FALHAS")
	total=$(grep -c "^OK" "$LOGS/$t.log")
	if [ "$rc" -eq 0 ]; then
		echo "PASSOU  $t  ($total verificações OK)"
	else
		echo "FALHOU  $t  (saída $rc, $resumo linhas de falha)"
		FALHAS=$((FALHAS + 1))
	fi
done

echo "--- rede (três processos)"
if GODOT="$GODOT" bash "$PROJETO/tests/comboio_rede.sh" "$LOGS/rede" > "$LOGS/rede_resumo.log" 2>&1; then
	echo "PASSOU  comboio_rede  (servidor + dois clientes)"
else
	echo "FALHOU  comboio_rede  (ver $LOGS/rede_resumo.log)"
	FALHAS=$((FALHAS + 1))
fi

ERROS=$(grep -l "SCRIPT ERROR\|Parse Error" "$LOGS"/*.log "$LOGS"/rede/*.log 2>/dev/null | wc -l)
echo "--- logs com erro de script: $ERROS"

if [ "$FALHAS" -eq 0 ] && [ "$ERROS" -eq 0 ]; then
	echo "COMBOIO: TODOS OS TESTES PASSARAM"
	exit 0
fi
echo "COMBOIO: HÁ FALHAS ($FALHAS testes; logs em $LOGS)"
exit 1

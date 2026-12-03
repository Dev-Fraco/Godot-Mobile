#!/usr/bin/env bash
# Teste de rede do Comboio Fantasma: um servidor e dois clientes, cada um num processo Godot headless separado,
# conectados por ENet em 127.0.0.1. Uso: GODOT=/caminho/do/godot bash tests/comboio_rede.sh [pasta_de_logs]
set -u
PROJETO="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
LOGS="${1:-$PROJETO/build/rede_logs}"
mkdir -p "$LOGS"
rm -f "$LOGS"/*.log

timeout 300 "$GODOT" --headless --path "$PROJETO" -s res://tests/comboio_rede_servidor.gd > "$LOGS/servidor.log" 2>&1 &
PID_SERVIDOR=$!

for _ in $(seq 1 120); do
	grep -q "SERVIDOR_PRONTO" "$LOGS/servidor.log" 2>/dev/null && break
	sleep 0.5
done
if ! grep -q "SERVIDOR_PRONTO" "$LOGS/servidor.log" 2>/dev/null; then
	echo "FALHA: o servidor não ficou pronto"
	kill "$PID_SERVIDOR" 2>/dev/null
	cat "$LOGS/servidor.log"
	exit 1
fi

timeout 240 "$GODOT" --headless --path "$PROJETO" -s res://tests/comboio_rede_cliente.gd -- --time=0 > "$LOGS/cliente_a.log" 2>&1 &
PID_A=$!
timeout 240 "$GODOT" --headless --path "$PROJETO" -s res://tests/comboio_rede_cliente.gd -- --time=1 > "$LOGS/cliente_b.log" 2>&1 &
PID_B=$!

wait "$PID_A"; RA=$?
wait "$PID_B"; RB=$?
wait "$PID_SERVIDOR"; RS=$?

echo "--- cliente A (time 0): saída $RA"
grep -E "^(OK|FALHA)|TODOS|FALHAS" "$LOGS/cliente_a.log"
echo "--- cliente B (time 1): saída $RB"
grep -E "^(OK|FALHA)|TODOS|FALHAS" "$LOGS/cliente_b.log"
echo "--- servidor: saída $RS"
grep -E "SERVIDOR_PRONTO|RESULTADO|FALHA" "$LOGS/servidor.log"

ERROS=$(grep -c "SCRIPT ERROR\|Parse Error" "$LOGS"/*.log | awk -F: '{s+=$2} END {print s+0}')
echo "--- erros de script nos logs: $ERROS"

if [ "$RA" -eq 0 ] && [ "$RB" -eq 0 ] && [ "$RS" -eq 0 ] && [ "$ERROS" -eq 0 ]; then
	echo "REDE: TODOS OS PROCESSOS PASSARAM"
	exit 0
fi
echo "REDE: HÁ FALHAS (logs em $LOGS)"
exit 1

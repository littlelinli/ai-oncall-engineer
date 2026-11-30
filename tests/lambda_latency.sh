#!/usr/bin/env bash
# Время работы Lambda по НАСТОЯЩИМ вызовам за последние дни (CloudWatch Logs Insights).
# Это не синтетика: берутся все запуски, которые были (алармы, агенты, сайт).
# Запуск в CloudShell из корня репозитория:  bash tests/lambda_latency.sh [дней, по умолчанию 14]
# Логи Lambda хранятся 14 дней, поэтому больше 14 брать нет смысла.
set -euo pipefail
DAYS="${1:-14}"
REGION="${AWS_REGION:-eu-north-1}"
END=$(date +%s)
START=$((END - DAYS * 86400))
OUT="tests/results/lambda-latency-$(date -u +%Y%m%d-%H%M).txt"
mkdir -p tests/results

run() {  # $1 = лог-группа, $2 = запрос
  local id status
  id=$(aws logs start-query --region "$REGION" --log-group-name "$1" \
        --start-time "$START" --end-time "$END" --query-string "$2" --query queryId --output text 2>/dev/null) || {
    echo "  (нет лог-группы $1)"; return; }
  for _ in $(seq 60); do
    status=$(aws logs get-query-results --region "$REGION" --query-id "$id" --query status --output text)
    [ "$status" = "Complete" ] && break
    sleep 1
  done
  local rows
  rows=$(aws logs get-query-results --region "$REGION" --query-id "$id" \
    --query 'results[][].[field,value]' --output text)
  if [ -n "$rows" ]; then echo "$rows" | sed 's/^/  /'; else echo "  нет данных за период"; fi
}

{
echo "Инструмент: CloudWatch Logs Insights, период: последние $DAYS дн., регион $REGION, $(date -u)"
echo
echo "== Длительность Lambda (строки REPORT): число вызовов, p50, p95, максимум, мс"
for fn in incident-analyzer kezekshi-llm kezekshi-ml kezekshi-ingest kezekshi-api kezekshi-predictor kezekshi-account; do
  echo "$fn:"
  run "/aws/lambda/$fn" 'filter @type = "REPORT"
    | stats count(*) as calls, pct(@duration, 50) as p50_ms, pct(@duration, 95) as p95_ms, max(@duration) as max_ms'
done

echo
echo "== Холодные старты (есть Init Duration): сколько и сколько длится инициализация, мс"
for fn in incident-analyzer kezekshi-llm kezekshi-ml kezekshi-ingest; do
  echo "$fn:"
  run "/aws/lambda/$fn" 'filter @type = "REPORT" and ispresent(@initDuration)
    | stats count(*) as cold_starts, pct(@initDuration, 50) as init_p50_ms, max(@initDuration) as init_max_ms'
done

echo
echo "== Генерация своей LLM глазами анализатора (поле llm.seconds), с"
run "/aws/lambda/incident-analyzer" 'filter ispresent(llm.seconds)
  | stats count(*) as calls, pct(llm.seconds, 50) as p50_s, pct(llm.seconds, 95) as p95_s, max(llm.seconds) as max_s'

echo
echo "== От перехода аларма в ALARM до отправки уведомлений (timing.alarm_to_notify_s), с"
echo "   (поле есть в инцидентах после обновления анализатора)"
run "/aws/lambda/incident-analyzer" 'filter ispresent(timing.alarm_to_notify_s)
  | stats count(*) as incidents, pct(timing.alarm_to_notify_s, 50) as p50_s,
          pct(timing.alarm_to_notify_s, 95) as p95_s, max(timing.alarm_to_notify_s) as max_s'
echo "   по источнику текста (llm или шаблон):"
run "/aws/lambda/incident-analyzer" 'filter ispresent(timing.text_source)
  | stats count(*) as incidents by timing.text_source'
} | tee "$OUT"

echo
echo "Сохранено: $OUT"

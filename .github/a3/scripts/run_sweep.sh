#!/usr/bin/env bash
# P5 remeasurement runner (post-O2 adoption; same grid/procedure as P2): 27 variants x 7 scenarios x seeds 0..19 x 8 strategies.
# The middle variant (drop0.5_delay1-2_sep0.5) was already produced by the
# pre-measurement run with identical arguments; it is skipped if present.
set -u
if [[ -n "${DOTNET_ROOT:-}" ]]; then export PATH="$DOTNET_ROOT:$PATH"; fi
export DOTNET_CLI_TELEMETRY_OPTOUT=1
REPO=${FOOTPRINT_REPO:-$HOME/workspace/footprint/repo}
VARIANTS=${FOOTPRINT_VARIANTS:-$HOME/workspace/footprint/p2-sweep/variants}
RESULTS=${FOOTPRINT_RESULTS:-$HOME/workspace/footprint/p5-remeasurement/results}
LOG=${FOOTPRINT_LOG:-$HOME/workspace/footprint/p5-remeasurement/run_log.tsv}
cd "$REPO"
echo -e "variant\tstatus\tseconds\tstrategy_runs" > "$LOG"
for v in $(ls "$VARIANTS" | sort); do
  out="$RESULTS/$v"
  if [[ -f "$out/manifest.json" ]]; then
    echo -e "$v\tpreexisting\t0\t1120" >> "$LOG"
    continue
  fi
  start=$(date +%s%N)
  msg=$(dotnet run --no-build -c Release --project src/FootprintSim.Cli -- evaluate \
    --scenarios "$VARIANTS/$v" --seeds 0..19 --strategies all \
    --output "$out" 2>&1 | tail -1)
  end=$(date +%s%N)
  secs=$(python3 -c "print(f'{($end-$start)/1e9:.2f}')")
  if [[ "$msg" == Evaluation\ completed:* ]]; then
    runs=$(echo "$msg" | sed -E 's/.*: ([0-9]+) strategy runs.*/\1/')
    echo -e "$v\tok\t$secs\t$runs" >> "$LOG"
  else
    echo -e "$v\tFAILED\t$secs\t0" >> "$LOG"
    echo "$msg" > "$out.failure.txt"
  fi
done
echo "SWEEP DONE"

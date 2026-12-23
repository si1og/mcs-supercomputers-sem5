#!/usr/bin/env bash
set -euo pipefail

projectDir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
launcher=${MPI_RUN:-"$HOME/coursework-mpi/mpi-run"}
timingPattern='^[1-9][0-9]*,[1-9][0-9]*(,[0-9]+\.[0-9]+){6}$'
input=${1:?Usage: benchmark.sh INPUT.csv NEW_OUTPUT_DIR [REPETITIONS]}
output=${2:?Output directory is required}
repeats=${3:-5}
[[ "$repeats" =~ ^[1-9][0-9]*$ ]]
mkdir -- "$output"
output=$(cd -- "$output" && pwd)
reference="$output/reference.bin"
export OMP_DYNAMIC=false OMP_PLACES=cores OMP_PROC_BIND=close

runMode() {
  local mode=$1 action=$2
  local ranks threads mapping flag
  case "$mode" in
    seq) "$projectDir/build/similarity" --seq "$input" "$action" "$reference"; return ;;
    omp1|omp2) OMP_NUM_THREADS=${mode#omp} "$projectDir/build/similarity" --omp "$input" "$action" "$reference"; return ;;
    mpi2) ranks=2; threads=1; mapping=ppr:1:node; flag=--mpi ;;
    mpi4) ranks=4; threads=1; mapping=ppr:2:node; flag=--mpi ;;
    hybrid) ranks=2; threads=2; mapping=ppr:1:node:PE=2; flag=--hybrid ;;
  esac
  OMP_NUM_THREADS=$threads "$launcher" -n "$ranks" --map-by "$mapping" --bind-to core \
    -x OMP_NUM_THREADS -x OMP_DYNAMIC -x OMP_PLACES -x OMP_PROC_BIND \
    "$projectDir/build/similarity" "$flag" "$input" "$action" "$reference"
}

printf 'query_app_id,related_app_id,cosine_similarity\n' > "$output/top10.csv"
runMode seq save >> "$output/warmup.csv" 2>> "$output/top10.csv"
for mode in omp1 omp2 mpi2 mpi4 hybrid; do
  printf 'Warmup %s\n' "$mode"
  runMode "$mode" check >> "$output/warmup.csv" 2>> "$output/checks.log"
done

printf 'mode,trial,ranks,threads,prepare_s,distribute_s,compute_s,reduce_s,result_s,total_s\n' > "$output/timings.csv"
for ((trial = 1; trial <= repeats; ++trial)); do
  for mode in seq omp1 omp2 mpi2 mpi4 hybrid; do
    printf 'Trial %s/%s %s\n' "$trial" "$repeats" "$mode"
    result=$(runMode "$mode" check 2>> "$output/checks.log")
    if [[ ! "$result" =~ $timingPattern ]]; then
      printf 'Invalid timing row for %s: %s\n' "$mode" "$result" >&2
      exit 1
    fi
    printf '%s,%s,%s\n' "$mode" "$trial" "$result" >> "$output/timings.csv"
  done
done
printf 'Wrote %s\n' "$output/timings.csv"

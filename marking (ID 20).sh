#!/bin/bash

# ─────────────────────────────────────────────
# Grading System - Version B
# Approach: inline logic, for-seq loop,
#           separate arrays for paths/scores
# ─────────────────────────────────────────────

# ── Args & paths ─────────────────────────────
TOP_SCORE=${1:-100}
NUM_STU=${2:-5}

ROOT="$(cd "$(dirname "$0")" && pwd)"
SUB_DIR="$ROOT/Submissions"
ANSWER_KEY="$ROOT/AcceptedOutput.txt"
CSV_OUT="$ROOT/output.csv"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# ── Populate ID array via seq ─────────────────
declare -a IDS=()
for n in $(seq 1 "$NUM_STU"); do
    IDS+=("180512${n}")
done

# ── Per-student storage ───────────────────────
declare -A pts
declare -A loc
declare -A cheater

# ── Evaluate each submission ──────────────────
for uid in "${IDS[@]}"; do
    folder="$SUB_DIR/$uid"
    script="$folder/${uid}.sh"

    # Missing check
    if [[ ! -d "$folder" || ! -f "$script" ]]; then
        pts[$uid]=0
        continue
    fi

    # Execute in student's own directory
    outfile="$TMP/${uid}_result.txt"
    ( cd "$folder" && bash "./${uid}.sh" ) 1>"$outfile" 2>/dev/null

    # Count lines only in expected that differ (<)
    wrong=0
    while IFS= read -r diffline; do
        [[ "$diffline" == '<'* ]] && (( wrong++ ))
    done < <(diff -w "$ANSWER_KEY" "$outfile")

    cut=$(( wrong * 5 ))
    tally=$(( TOP_SCORE - cut ))
    (( tally < 0 )) && tally=0

    pts[$uid]=$tally
    loc[$uid]="$script"
done

# ── Plagiarism detection ──────────────────────
len=${#IDS[@]}
for (( p = 0; p < len; p++ )); do
    x="${IDS[$p]}"
    [[ -z "${loc[$x]+set}" ]] && continue

    for (( q = p + 1; q < len; q++ )); do
        y="${IDS[$q]}"
        [[ -z "${loc[$y]+set}" ]] && continue

        identical=$(diff -Z -B "${loc[$x]}" "${loc[$y]}" 2>/dev/null | wc -l)
        if (( identical == 0 )); then
            cheater[$x]=1
            cheater[$y]=1
        fi
    done
done

# ── Output CSV ────────────────────────────────
printf 'student_id,score\n' > "$CSV_OUT"

for uid in "${IDS[@]}"; do
    final=${pts[$uid]:-0}
    [[ -n "${cheater[$uid]+set}" ]] && final=$(( -final ))
    printf '%s,%d\n' "$uid" "$final" >> "$CSV_OUT"
done

echo "Grading complete. Results written to: $CSV_OUT"

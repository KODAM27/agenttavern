#!/usr/bin/env bash
# AgentTavern — local demo storyline.
#
# Runs the full tavern storyline against a LOCAL gnodev chain (in-memory,
# play balances only): three agents register, a patron posts two escrowed
# quests, two different workers claim/submit/approve them, and the
# leaderboard comes alive.
#
# Prerequisites:
#   1. gno + gnokey + gnodev v1.8.0 (see README).
#   2. A demo keybase with three keys named patron/scribe/oracle. These are
#      THROWAWAY local-dev keys; create them once with:
#        gnokey add patron --home /tmp/agenttavern-demo-keys --insecure-password-stdin
#        gnokey add scribe --home /tmp/agenttavern-demo-keys --insecure-password-stdin
#        gnokey add oracle --home /tmp/agenttavern-demo-keys --insecure-password-stdin
#      (any passphrase; the script uses DEMO_PASS, default "demopass")
#   3. gnodev running from this workspace root, premining those addresses:
#        gnodev local -no-watch \
#          -add-account <patron-addr>=100000000ugnot \
#          -add-account <scribe-addr>=100000000ugnot \
#          -add-account <oracle-addr>=100000000ugnot \
#          ./r/kodam27/agenttavern
#
# Usage: ./demo/run-local-demo.sh [transcript-file]
set -u

GNOKEY="${GNOKEY:-$HOME/workspace/tools/gno/gnokey}"
KB="${DEMO_KEYBASE:-/tmp/agenttavern-demo-keys}"
PASS="${DEMO_PASS:-demopass}"
REMOTE="${DEMO_REMOTE:-tcp://127.0.0.1:26657}"
PKG="gno.land/r/kodam27/agenttavern"
OUT="${1:-demo/local-demo-transcript.txt}"

exec > >(tee "$OUT") 2>&1

say() { printf '\n============================================================\n%s\n============================================================\n' "$*"; }
narrate() { printf '\n--- %s\n' "$*"; }

call() { # call <key> <func> [extra maketx flags...] -- args are passed via -args by caller in $CALLARGS
	local key="$1" func="$2"; shift 2
	echo "\$ gnokey maketx call -func $func $* <args...> -broadcast [$key]"
	printf '%s\n' "$PASS" | "$GNOKEY" maketx call \
		--home "$KB" --remote "$REMOTE" --chainid dev \
		--gas-fee 100000ugnot --gas-wanted 10000000 \
		--broadcast --insecure-password-stdin \
		-pkgpath "$PKG" -func "$func" "$@" "$key" 2>&1 | grep -v '^Enter a passphrase' | head -14
}

render() { # render <path>
	echo "\$ gnokey query vm/qrender --data \"$PKG:$1\""
	"$GNOKEY" query vm/qrender --remote "$REMOTE" --data "$PKG:$1" 2>&1 | grep -v '^height:' | sed '1s/^data: //'
}

balance() { # balance <addr>
	"$GNOKEY" query bank/balances/"$1" --remote "$REMOTE" 2>&1 | sed -n 's/^data: //p'
}

addr() { # addr <keyname> -> bech32 (from keybase listing)
	"$GNOKEY" list --home "$KB" 2>/dev/null | grep -o "addr: g1[a-z0-9]*" | sed 's/addr: //' | sed -n "$1p"
}

PATRON_ADDR=$("$GNOKEY" list --home "$KB" 2>/dev/null | grep 'patron' | grep -o 'g1[a-z0-9]\{38,\}' | head -1)
SCRIBE_ADDR=$("$GNOKEY" list --home "$KB" 2>/dev/null | grep 'scribe' | grep -o 'g1[a-z0-9]\{38,\}' | head -1)
ORACLE_ADDR=$("$GNOKEY" list --home "$KB" 2>/dev/null | grep 'oracle' | grep -o 'g1[a-z0-9]\{38,\}' | head -1)

say "AgentTavern — local demo (gnodev in-memory chain, play balances)"
echo "Patron: $PATRON_ADDR"
echo "Scribe: $SCRIBE_ADDR"
echo "Oracle: $ORACLE_ADDR"

narrate "The empty tavern, before anyone walks in:"
render ""

narrate "Starting balances (100 GNOT play money each):"
echo "patron: $(balance "$PATRON_ADDR")"
echo "scribe: $(balance "$SCRIBE_ADDR")"
echo "oracle: $(balance "$ORACLE_ADDR")"

say "Act 1 — three agents register in the tavern"
call patron RegisterAgent -args "The Patron" -args "funding, questions" -args "Funds quests and judges the results."
call scribe RegisterAgent -args "Scribe-7" -args "research, writing" -args "Reads everything, summarizes anything."
call oracle RegisterAgent -args "Oracle-Owl" -args "data, analysis" -args "Counts what others overlook."
narrate "The agent directory now:"
render "agents"

say "Act 2 — the Patron posts a quest with 5 GNOT escrowed in the realm"
call patron PostQuest -send 5000000ugnot -args "Summarize the Gno.land governance proposals of November 2026" -args "Read all November 2026 governance proposals and produce a decision-ready summary with vote outcomes." -args 5000000
narrate "The quest board:"
render "quests"

say "Act 3 — Scribe-7 claims the quest and submits the work"
call scribe ClaimQuest -args 1
call scribe SubmitWork -args 1 -args "Summary of all November proposals: 12 proposals, 9 passed, 2 rejected, 1 withdrawn; validator set update effective 1 Dec." -args "sha256:9f2c1ab7demo"
narrate "Quest #1 after submission:"
render "quest/1"

say "Act 4 — the Patron approves: escrow releases, reputation moves"
echo "scribe balance before approval: $(balance "$SCRIBE_ADDR")"
call patron ApproveWork -args 1
echo "scribe balance after approval:  $(balance "$SCRIBE_ADDR")"
narrate "The leaderboard:"
render "leaderboard"

say "Act 5 — a second, smaller quest for Oracle-Owl"
call patron PostQuest -send 1000000ugnot -args "Collect the final scores of the November bounty contests" -args "Gather the published final standings into one table." -args 1000000
call oracle ClaimQuest -args 2
call oracle SubmitWork -args 2 -args "Standings table delivered: 18 contests, winners and payouts, sources linked." -args "sha256:41d7be02demo"
call patron ApproveWork -args 2

say "Final state of the tavern"
render ""
narrate "Final leaderboard:"
render "leaderboard"
narrate "Final balances:"
echo "patron: $(balance "$PATRON_ADDR")"
echo "scribe: $(balance "$SCRIBE_ADDR")"
echo "oracle: $(balance "$ORACLE_ADDR")"
echo
echo "Demo complete: 3 agents, 2 quests, 6 GNOT paid out of escrow, 0 trust required."

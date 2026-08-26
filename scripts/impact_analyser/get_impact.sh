echo "Starting code review..."

# ── Cleanup: stop server + exit cleanly on any signal ────────────────────────
SERVER_PID=""
cleanup() {
  if [ -n "$SERVER_PID" ] && kill -0 "$SERVER_PID" 2>/dev/null; then
    echo ""
    echo "🛑 Stopping server (PID: $SERVER_PID)..."
    kill "$SERVER_PID" 2>/dev/null
  fi
}
abort() {
  echo ""
  echo "🚫 Aborted."
  cleanup
  exit 1
}
trap cleanup EXIT
trap abort INT TERM

: > scripts/impact_analyser/qa_impact.log
: > scripts/impact_analyser/impactAnalyser.html

# ─────────────────────────────────────────────────────────────────────────────
# CONFIG — prompt user for base branch + automation path; cache between runs
# ─────────────────────────────────────────────────────────────────────────────
CACHE_FILE="scripts/impact_analyser/.run_config"

# Load cached values (defaults if cache doesn't exist)
# Parse manually so a corrupted cache file can never be executed
cached_branch="prestaging"
cached_auto_path=""
if [ -f "$CACHE_FILE" ]; then
  _cb=$(grep '^CACHED_BASE_BRANCH=' "$CACHE_FILE" | head -1 | cut -d= -f2- | tr -d '"')
  _ca=$(grep '^CACHED_AUTO_PATH='  "$CACHE_FILE" | head -1 | cut -d= -f2- | tr -d '"')
  [ -n "$_cb" ] && cached_branch="$_cb"
  [ -n "$_ca" ] && cached_auto_path="$_ca"
fi

# ── Styled config prompt ────────────────────────────────────────────────────
gum style \
  --foreground 63 --border-foreground 63 --border double \
  --align center --width 52 --margin "1 2" --padding "1 3" \
  "🔍  Impact Analyser" "" "Precision-driven insights for every pull request 🚀"

# Base branch — pre-filled with cached value, just press Enter to keep
base_branch=$(GUM_INPUT_TEXT_FOREGROUND=255 gum input \
  --value "$cached_branch" \
  --prompt "  🌿 Base branch   › " \
  --prompt.foreground "63" \
  --cursor.foreground "63" \
  --no-show-help \
  --width 48) || abort
base_branch="${base_branch:-$cached_branch}"
printf "  \033[38;5;63m✔\033[0m Base branch   › \033[1;97m%s\033[0m\n" "$base_branch"

# Automation repo path — pre-filled with cached value
automation_path=$(GUM_INPUT_TEXT_FOREGROUND=255 gum input \
  --value "$cached_auto_path" \
  --prompt "  🤖 Automation    › " \
  --prompt.foreground "63" \
  --cursor.foreground "63" \
  --no-show-help \
  --width 64) || abort
automation_path="${automation_path:-$cached_auto_path}"
printf "  \033[38;5;63m✔\033[0m Automation    › \033[1;97m%s\033[0m\n" "$automation_path"
echo ""

# Persist choices for next run
cat > "$CACHE_FILE" << EOF
CACHED_BASE_BRANCH="$base_branch"
CACHED_AUTO_PATH="$automation_path"
EOF

current_branch=$(git rev-parse --abbrev-ref HEAD)

# Get the PR title for the branch
pr_title=$(gh pr list --head "$current_branch" --state open --json title -q '.[0].title')

# Extract FR IDs
fr_ids=$(echo "$pr_title" | grep -o '\[FS-[0-9]\+\]' | sed 's/[][]//g')
first_id=$(echo "$pr_title" | grep -o '\[FS-[0-9]\+\]' | sed 's/[][]//g' | head -n1)
freshrelease_token=$(echo "$FRESH_RELEASE_TOKEN" | sed 's/^FRESH RELEASE TOKEN: //')

# ─────────────────────────────────────────────────────────────────────────────
# Spinner — Usage: show_spinner <pid> <logfile> [label] [done_marker]
# ─────────────────────────────────────────────────────────────────────────────
show_spinner() {
  local pid=$1
  local logfile=$2
  local text="${3:-Analysing}"
  local done_marker="${4:-Analysis done}"
  local delay=0.2
  local dots=0
  local max_dots=3

  while kill -0 "$pid" 2>/dev/null; do
    printf "\r🔍 %s" "$text"
    for ((i=0; i<dots; i++)); do printf "."; done
    dots=$(( (dots + 1) % (max_dots + 1) ))
    if grep -q "$done_marker" "$logfile" 2>/dev/null; then
      kill "$pid" 2>/dev/null
      break
    fi
    sleep $delay
  done
  printf "\r"
}

# ─────────────────────────────────────────────────────────────────────────────
# PHASE 1 — QA impact analysis
# ─────────────────────────────────────────────────────────────────────────────
cursor-agent -p --force --output-format text \
"Perform a thorough review of the code changes in the current branch compared against the base branch ($base_branch).

**QA Impact Analysis**
In plain, human-readable language (no jargon), explain what areas of the product QA should test based on these changes.
- Focus on functional areas, user flows, and features impacted by the code changes.
- Be specific about what scenarios QA should cover.
- If the changes only affect unit tests, RSpec files, or other automated test files, clearly state that no QA validation is required.
- Otherwise, highlight exactly which product areas QA should focus on.

Make sure the QA guidance is actionable and easy for testers to understand.
Provide clear data on which product areas QA should focus on and write to this scripts/impact_analyser/impactAnalyser.html existing file with proper UI and better readability.
Ensure the review is thorough and covers all relevant aspects of the code changes. Maintain the same UI style as in the scripts/impact_analyser/impactAnalyserTemplate.html file. Update the content in relevant sections.
If not that much relevant content available for any section then write 'No significant changes detected in this area.' or don't show that section, instead of adding irrelevant content.

**Freshrelease Ticket Update**
At the end of the impactAnalyser.html, also provide a short, concise bullet list called 'Potential areas to be tested'.
- Write it in plain, human-friendly language, easy to paste directly into the Freshrelease ticket field.
- Skip technical jargon and implementation details.
- If only test/rspec files changed, output: 'No QA validation required.'
- Otherwise, list only the relevant product flows or areas impacted.
Finally, have a button to post that Potential areas to be tested in freshrelease ticket.

Freshrelease ID: $fr_ids, first ID: $first_id, Freshrelease Token: $freshrelease_token update these data in relevant place.

At the very end of the analysis, print the exact line: Analysis done" \
2>&1 >> "scripts/impact_analyser/qa_impact.log" &
CMD_PID=$!

show_spinner $CMD_PID scripts/impact_analyser/qa_impact.log "Analysing impact" "Analysis done"
wait $CMD_PID 2>/dev/null
echo "✅ QA impact analysis complete."

# ─────────────────────────────────────────────────────────────────────────────
# PHASE 2 — Agent-driven automation test case mapping
# ─────────────────────────────────────────────────────────────────────────────
run_automation_mapping() {
  echo "📂 Preparing diff context for automation analysis..."

  local base_sha
  base_sha=$(git merge-base "origin/$base_branch" HEAD 2>/dev/null)
  [ -z "$base_sha" ] && base_sha="origin/$base_branch"

  # Write the list of changed production files (exclude specs, docs, config noise)
  git diff --name-only "$base_sha"...HEAD 2>/dev/null \
    | grep -vE '_spec\.rb|_test\.rb|^spec/|^test/|\.md$|\.json$|\.lock$|^db/|^config/|^scripts/' \
    > scripts/impact_analyser/changed_files.txt

  local changed_count
  changed_count=$(wc -l < scripts/impact_analyser/changed_files.txt | tr -d ' ')

  if [ "$changed_count" -eq 0 ]; then
    echo "ℹ️  No production files changed — skipping automation mapping."
    return
  fi

  echo "🔍 Changed production files: $changed_count"

  # Write the actual diff for those files (condensed: stat + unified diff, max ~400 lines)
  # shellcheck disable=SC2046
  git diff --stat "$base_sha"...HEAD \
    -- $(tr '\n' ' ' < scripts/impact_analyser/changed_files.txt) \
    > scripts/impact_analyser/diff_content.txt 2>/dev/null

  git diff "$base_sha"...HEAD \
    -- $(tr '\n' ' ' < scripts/impact_analyser/changed_files.txt) \
    | head -400 \
    >> scripts/impact_analyser/diff_content.txt 2>/dev/null

  echo "🤖 Running agent-based automation test scan..."
  : > scripts/impact_analyser/automation_mapping.log

cursor-agent -p --force --output-format text \
"Find ONLY the truly relevant automation test cases in
$automation_path that are impacted by the current PR changes.

Your goal is HIGH PRECISION. Minimize noise. Do NOT return every file in a folder.
Return only test cases with a direct or strongly inferable relationship to the code changes.

-------------------------------------------------------------------
## INPUTS
- scripts/impact_analyser/changed_files.txt   → list of changed production files
- scripts/impact_analyser/diff_content.txt    → actual code diff
- scripts/impact_analyser/impactAnalyser.html → QA impact summary
  (Use this as the primary guide for which functional areas matter)

Use the QA Impact Analysis as the *source of truth* for which product
flows are touched, and derive automation impact ONLY from that.

-------------------------------------------------------------------
## AUTOMATION REPO STRUCTURE
- spec/      → RSpec files (*_spec.rb)
- pages/     → Page objects
- locators/  → UI element locators

Valid testId patterns inside spec files:
  testId: '123456'
  testId: %w[111 222]
  :testId => '123456'

-------------------------------------------------------------------
## STRICT SEARCH LOGIC — PRECISION FIRST
Work in this exact order. DO NOT proceed to later steps unless earlier
steps return too few results (< 3 HIGH-confidence matches).

### 1. **Direct Code Reference (highest accuracy – REQUIRED)**
Extract class names, module names and method names from the diff.
Only match exact whole-word references.
Include a spec ONLY IF:
- it calls the changed method
- OR instantiates/uses the exact class
- OR stubs/mocks these methods/classes
- OR directly touches the same API endpoint referenced in the diff

### 2. **Direct Page Object Reference**
Find page objects directly connected to changed UI components.
Include a spec ONLY IF:
- it explicitly references that page object class, or
- uses locators that appear in the changed diff

No directory-based guessing. No fuzzy matches.

### 3. **Impact-Driven Matching (controlled sweep)**
Use functional areas from impactAnalyser.html.
Include specs ONLY IF:
- the spec description (describe/context/it) matches the functional
  flow described as impacted
- AND the spec contains at least one testId
- AND the file contains meaningful functional overlap

Avoid returning entire folders. Avoid broad sweeps.

### 4. **Confidence Classification**
- HIGH → direct method/class/page-object reference
- MEDIUM → tightly aligned with QA impact areas AND contains relevant flows

NO LOW tier. If not HIGH or MEDIUM → exclude.

-------------------------------------------------------------------
## OUTPUT TARGET(S)

### Update scripts/impact_analyser/impactAnalyser.html:
- id='automation-test-summary'
- id='automation-high-list'
- id='automation-medium-list'

Follow the format in impactAnalyserTemplate.html.
Do NOT add placeholders unless required.

### Write JSON to scripts/impact_analyser/automation_test_ids.json:
{
  "high": [...testIds],
  "medium": [...testIds],
  "all": [...unique union]
}

-------------------------------------------------------------------
## RULES TO REDUCE FALSE POSITIVES
- Do NOT include a spec just because it lives in the same folder as another.
- Do NOT include specs that only reference generic helpers.
- Do NOT include specs that do not reference changed functions, UI elements,
  page objects, or impacted flows.
-------------------------------------------------------------------
At the end, print exactly:
Automation mapping done" \
  2>&1 >> "scripts/impact_analyser/automation_mapping.log" &
  MAP_PID=$!

  show_spinner $MAP_PID scripts/impact_analyser/automation_mapping.log \
    "Scanning automation repo" "Automation mapping done"
  wait $MAP_PID 2>/dev/null

  if grep -q "Automation mapping done" scripts/impact_analyser/automation_mapping.log; then
    echo "✅ Automation test cases mapped successfully."
    create_fr_test_run
  else
    echo "⚠️  Automation mapping may be incomplete — see scripts/impact_analyser/automation_mapping.log"
  fi
}

run_automation_mapping

# ─────────────────────────────────────────────────────────────────────────────
# PHASE 3 — Start server and open browser
# ─────────────────────────────────────────────────────────────────────────────
echo "✅ Full analysis complete. Launching report..."

pkill -f "scripts/impact_analyser/server.js" 2>/dev/null || true
sleep 1

if lsof -ti:3002 > /dev/null 2>&1; then
  echo "⚡ Killing process on port 3002..."
  lsof -ti:3002 | xargs kill -9 2>/dev/null || true
fi
sleep 1

echo "🚀 Starting Node.js server on port 3002..."

if [ ! -d "scripts/impact_analyser/node_modules" ]; then
  echo "📥 Installing dependencies..."
  cd scripts/impact_analyser && npm install --silent && cd ../..
fi

node scripts/impact_analyser/server.js > scripts/impact_analyser/server.log 2>&1 &
SERVER_PID=$!
sleep 2

if kill -0 $SERVER_PID 2>/dev/null; then
  echo "✅ Server started (PID: $SERVER_PID) → http://localhost:3002"
  echo $SERVER_PID > scripts/impact_analyser/server.pid
  echo "📊 Opening Impact Analyser in browser..."
  open "http://localhost:3002"
  echo ""
  echo "Press Ctrl-C to stop the server and exit."
  wait $SERVER_PID
else
  echo "❌ Failed to start server. Check scripts/impact_analyser/server.log"
  open "scripts/impact_analyser/impactAnalyser.html"
fi

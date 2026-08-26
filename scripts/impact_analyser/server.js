const express = require('express');
const path = require('path');
const cors = require('cors');
const fetch = require('node-fetch');

const app = express();
const PORT = 3002;

// Enable CORS for all routes
app.use(cors());
app.use(express.json());

// Serve static files from the current directory
app.use(express.static(__dirname));

// Main route - serve the impactAnalyser.html
app.get('/', (req, res) => { 
    res.sendFile(path.join(__dirname, 'impactAnalyser.html'));
});

// ── Shared helper: post a comment to a Freshrelease ticket ───────────────────
async function postTicketComment({ token, ticketId, content }) {
    const frHeaders = { 'Authorization': `Token ${token}`, 'Content-Type': 'application/json' };

    const issueResp = await fetch(`https://freshworks.freshrelease.com/FS/issues/${ticketId}`, {
        method: 'GET', headers: frHeaders
    });
    if (!issueResp.ok) throw new Error(`Could not fetch issue ${ticketId}: HTTP ${issueResp.status}`);

    const { issue } = await issueResp.json();
    const commentResp = await fetch(`https://freshworks.freshrelease.com/FS/issues/${issue.id}/comments`, {
        method: 'POST',
        headers: frHeaders,
        body: JSON.stringify({ content })
    });
    const result = await commentResp.json();
    if (!commentResp.ok) throw new Error(JSON.stringify(result));

    console.log(`💬 Comment posted to ticket ${ticketId}`);
    return result;
}

app.post('/api/freshrelease/:ticketId/comments', async (req, res) => {
    try {
        const { ticketId } = req.params;
        const { content, token } = req.body;
        const result = await postTicketComment({ token, ticketId, content });
        res.json({ success: true, data: result });
    } catch (error) {
        console.error('Comment proxy error:', error);
        res.status(500).json({ success: false, error: error.message });
    }
});

// ── Shared helper: add test cases to a run ───────────────────────────────────
async function addTestCasesToRun({ base, headers, testRunId, testCaseIds }) {
    const payload = {
        filter_rule:         [],
        test_case_keys:      testCaseIds.map(id => `TC-${id}`),
        section_subtree_ids: [],
        section_ids:         []
    };
    console.log(`Adding ${testCaseIds.length} test case(s) to run ${testRunId}…`);
    const resp = await fetch(`${base}/test_runs/${testRunId}/test_cases`, {
        method: 'PUT',
        headers,
        body: JSON.stringify(payload)
    });
    const body = await resp.json().catch(() => ({}));
    return { ok: resp.ok, status: resp.status, body };
}

// ── Freshrelease Test Run ─────────────────────────────────────────────────────
// POST /api/freshrelease/test-runs
//
// Create a new run (omit testRunId), or add to an existing one (supply testRunId).
// Body: { name?, testRunId?, testCaseIds: ["602857", ...], token, projectKey? }
app.post('/api/freshrelease/test-runs', async (req, res) => {
    try {
        const { name, testRunId: existingRunId, testCaseIds, token, ticketId, projectKey = 'FS' } = req.body;
        console.log(`Test run request — ticketId: ${ticketId}, existingRunId: ${existingRunId}, cases: ${testCaseIds?.length}`);

        if (!token)
            return res.status(400).json({ success: false, error: 'FR token is required.' });
        if (!testCaseIds?.length)
            return res.status(400).json({ success: false, error: 'No test case IDs provided.' });

        const headers = { 'Authorization': `Token ${token}`, 'Content-Type': 'application/json' };
        const base    = `https://freshworks.freshrelease.com/${projectKey}`;

        let testRunId = existingRunId;

        // ── Step 1 (skipped when adding to an existing run) ───────────────
        if (!testRunId) {
            const createPayload = {
                test_run: {
                    name:                name || 'Impact Analysis',
                    description:         null,
                    status:              null,
                    planning_jobs_count: null,
                    creator_id:          null,
                    owner_id:            null,
                    parent_id:           null
                }
            };
            console.log('Creating test run:', createPayload.test_run.name);
            const createResp = await fetch(`${base}/test_runs`, {
                method: 'POST', headers, body: JSON.stringify(createPayload)
            });
            if (!createResp.ok) {
                const err = await createResp.json().catch(() => ({}));
                console.error('FR create test run error:', err);
                return res.status(createResp.status).json({ success: false, error: err });
            }
            const createResult = await createResp.json();
            testRunId = createResult?.test_run?.id ?? createResult?.id;
            if (!testRunId)
                return res.status(500).json({ success: false, error: 'Could not parse test run ID from response.', raw: createResult });
            console.log(`✅ Test run created — ID: ${testRunId}`);
        }

        // ── Step 2: Add test cases ────────────────────────────────────────
        const { ok, status, body } = await addTestCasesToRun({ base, headers, testRunId, testCaseIds });
        const url = `https://freshworks.freshrelease.com/ws/${projectKey}/test-collection/test-runs/${testRunId}/test-cases`;

        if (!ok) {
            console.error('FR add test cases error:', body);
            // If we just created the run, return a partial success so the UI can still link to it
            return res.status(existingRunId ? status : 207).json({ success: false, partial: !existingRunId, url, error: body });
        }

        console.log(`✅ Test cases added. URL: ${url}`);
        // ── Step 3: Comment on the ticket (only for newly created runs) ───
        if (!existingRunId && ticketId && token) {
            const comment = `🚨 <strong>Impact Analyser - Test Run</strong> 🚨<br><br>🔗 <a href="${url}">Impacted Test Run</a>`;
            postTicketComment({ token, ticketId, content: comment }).catch(err =>
                console.warn('Ticket comment failed (non-fatal):', err.message)
            );
        }

        res.json({ success: true, url, testRunId });

    } catch (error) {
        console.error('Test run proxy error:', error);
        res.status(500).json({ success: false, error: error.message });
    }
});

// Start the server
app.listen(PORT, () => {
    console.log(`🚀 Impact Analyser server running on http://localhost:${PORT}`);
    console.log(`📊 Main page: http://localhost:${PORT}`);
    console.log(`📁 Static files served from: ${__dirname}`);
});

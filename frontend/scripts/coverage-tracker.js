/* eslint-disable */
(async () => {
  try {
    const prestagingCovSummary = require('../ember_prestaging_tracer/coverage-summary.json');
    const currentBranchCovSummary = require('../coverage/coverage-summary.json');
    const { fetchComments, addCommentToPR, deleteComment } = require('./utils/github-api-helpers');

    const { getPRFilenames } = require('./utils/git-helpers');
    const prFileNames = await getPRFilenames({ fileTypes: 'NEW,MODIFIED' });
    const commentTitle = 'Ember Coverage Tracker';

    const tracker = {};
    for (let filename of prFileNames) {
      filename = filename.replace('frontend/', '');
      const oldCoverage = prestagingCovSummary[filename];
      const newCoverage = currentBranchCovSummary[filename];
      if (oldCoverage || newCoverage) {
        const oldPct = oldCoverage && oldCoverage.lines && oldCoverage.lines.pct || 0;
        const newPct = newCoverage && newCoverage.lines && newCoverage.lines.pct || 0;
        if(oldPct === newPct) continue;
        tracker[filename] = [oldPct, newPct];
      }
    }

    if (!Object.keys(tracker).length) {
      console.log('No coverage changes found');
      return;
    }

		let comment = `## ${commentTitle}\n`;
		comment += '✅ coverage inc with >= 85% || 🟧 coverage inc with < 85% || ❌ coverage decrease\n\n';
		for (let filename in tracker) {
			const [oldPct, newPct] = tracker[filename];
			const coloredText = '(${\\color{' + (newPct > oldPct ? 'green' : 'red') + '}\\text{' + (newPct > oldPct ? 'Increased⬆️' : 'Decreased⬇️') + '}}$)';
			let statusIcon = '❌';
			if(newPct > oldPct) {
				statusIcon = newPct >= 85 ? '✅' : '🟧';
			}
			comment += `${statusIcon} frontend/${filename}: <b>${tracker[filename][0]}% → ${tracker[filename][1]}%</b> ${coloredText}\n`
		}
		comment += '\n<b>Note</b>: Recommended coverage should be min 85%.'

    const comments = await fetchComments();
    for (let comment of comments) {
      if (comment.body.includes(commentTitle)) {
        await deleteComment(comment.id);
        console.log('Deleted old comment!');
      }
    }
    await addCommentToPR(comment);
    console.log('Added coverage changes to the PR comment');
  } catch (e) {
    console.log(e);
    process.exit(1);
  }
})();

/* eslint-disable */
const https = require('https');

function httpRequest({ method, path, body, respondWithHeaders}) {
  return new Promise((resolve, reject) => {
    const req = https.request({
      hostname: 'api.github.com',
      path: path,
      method: method,
      headers: {
        'User-Agent': null,
        'Authorization': `Bearer ${process.env.GITHUB_TOKEN}`,
        'Accept': 'application/vnd.github.v3+json'
      },
    }, (response) => {
      response.setEncoding('utf-8');
      let responseData = '';
      response.on('data', (chunk) => {
        responseData += chunk;
      });
      response.on('end', () => {
        if (String(response.statusCode).startsWith('2')) {
					const data = responseData && JSON.parse(responseData);
          resolve(respondWithHeaders ? { data, headers: response.headers } : data);
        } else {
          reject(responseData);
        }
      });
    });

    req.on('error', (error) => {
      reject(error)
    });
    if (method === 'POST') {
      req.write(JSON.stringify({ body }));
    }
    req.end();
  });
}

async function fetchPaginatedData(url){
	const NEXT_PAGE_REGEX = /(?<=<)([\S]*)(?=>; rel="Next")/i;
  let pagesRemaining = true;
  let data = [];

  while (pagesRemaining) {
    const response = await httpRequest({
			path: url,
			method: 'GET',
			respondWithHeaders: true
		});

		if(response.data && response.data.length){
			data = [...data, ...response.data];
		}

    const linkHeader = response.headers.link;

    pagesRemaining = linkHeader && linkHeader.includes(`rel=\"next\"`);

    if (pagesRemaining) {
      url = linkHeader.match(NEXT_PAGE_REGEX)[0];
    }
  }

  return data;
}

function fetchComments() {
  return httpRequest({
    path: `/repos/${process.env.GITHUB_REPOSITORY}/issues/${process.env.PR_NUMBER}/comments`,
    method: 'GET'
  });
}

function addCommentToPR(comment) {
  return httpRequest({
    path: `/repos/${process.env.GITHUB_REPOSITORY}/issues/${process.env.PR_NUMBER}/comments`,
    method: 'POST',
    body: comment,
  });
}

function deleteComment(commentId) {
  return httpRequest({
    path: `/repos/${process.env.GITHUB_REPOSITORY}/issues/comments/${commentId}`,
    method: 'DELETE',
  });
}

function fetchRequestedReviewers() {
  return httpRequest({
    path: `/repos/${process.env.GITHUB_REPOSITORY}/pulls/${process.env.PR_NUMBER}/requested_reviewers`,
    method: 'GET'
  });
}

function fetchAllReviews(){
	return fetchPaginatedData(`/repos/${process.env.GITHUB_REPOSITORY}/pulls/${process.env.PR_NUMBER}/reviews?per_page=100`);
}

module.exports = {
  fetchComments,
  addCommentToPR,
  deleteComment,
	fetchRequestedReviewers,
	fetchAllReviews
}

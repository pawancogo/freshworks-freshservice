/* eslint-disable */

(async ()=>{
	const { fetchAllReviews, fetchRequestedReviewers } = require('./utils/github-api-helpers');
	const CODE_OWNERS = JSON.parse(process.env.CODE_OWNERS);
	const APPROVED_STATE = 'APPROVED';
	const COMMENTED_STATE = 'COMMENTED';
	let reviewedCodeOwners = [];

	function exitOnMissingApproval(){
		console.error(`❌ Missing code owner approval\n🔴 Approval of any one of the following code owners is required - ${CODE_OWNERS.toString()}`);
		process.exit(1);
	}

	async function getRequestedReviewers(){
		try{
			return await fetchRequestedReviewers();
		}
		catch(error){
			console.error(`Error fetching requested reviewers: ${error}`);
		}
	}

	async function getReviews(){
		try{
			return await fetchAllReviews();
		}
		catch(error){
			console.error(`Error fetching reviews: ${error}`);
			process.exit(1);
		}
	}

	const requestedReviewers = await getRequestedReviewers();

	if(requestedReviewers){
		const requestedReviewersArr = requestedReviewers.users.map(user=>user.login);
		reviewedCodeOwners = CODE_OWNERS.filter(owner=>!requestedReviewersArr.includes(owner));
	}

	if(!reviewedCodeOwners.length){
		exitOnMissingApproval();
	}

	const reviews = await getReviews();
	let ownersReview={};

	//*Checking in reverse to get latest status as response will be in chronological order
	for(let i=reviews.length-1; i>=0; i--){
		const reviewer = reviews[i].user.login
		if(reviewedCodeOwners.includes(reviewer)){
			if(!ownersReview[reviewer] || ownersReview[reviewer]=== COMMENTED_STATE ){
				ownersReview[reviewer] = reviews[i].state;
			}
		}
	}

	const isApproved = reviewedCodeOwners.some(owner=>ownersReview[owner]===APPROVED_STATE);

	if(!isApproved){
		exitOnMissingApproval();
	}

	console.log(`✅ Code owner approved`);
})()


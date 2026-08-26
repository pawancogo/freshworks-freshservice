import {
	create,
	count,
	clickable
} from 'ember-cli-page-object';

const listCard = ".list-container .card";
const nextBtn = "[data-test-id='next-btn']"

export default create({
	listCardCount: count(listCard),
	clickNextBtn: clickable(nextBtn)
});

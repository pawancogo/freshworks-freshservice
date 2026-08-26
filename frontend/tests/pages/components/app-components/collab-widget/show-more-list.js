import {
	create,
	count,
	clickable,
} from 'ember-cli-page-object';

const displayItem = '.display-item';
const showMoreBtn = "[data-test-id='show-more-btn']";

export default create({
	displayItemCount: count(displayItem),
	clickShowMoreBtn: clickable(showMoreBtn)
});

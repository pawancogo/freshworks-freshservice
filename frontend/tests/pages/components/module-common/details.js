import { isVisible, clickable, create } from 'ember-cli-page-object';

export default create({
	isShowPageVisible: isVisible('.entity-show-page'),
	hasPrevItem: isVisible('[data-test-id="item-prev-btn"]'),
	hasNextItem: isVisible('[data-test-id="item-next-btn"]'),
	goToPrevAdjacentPage: clickable('[data-test-id="item-prev-btn"]'),
	goToNextAdjacentPage: clickable('[data-test-id="item-next-btn"]'),
});

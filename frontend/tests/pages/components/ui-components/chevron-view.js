import {  isVisible, count, create, clickable, hasClass, collection } from 'ember-cli-page-object';

export default create({
	exists: isVisible('.chevron-list'),
	tooltipExists: isVisible('.chevron-state:first-child [id^="tippy-ember"]'),
	stages: count('.chevron-state'),
	navigateRight: clickable('.right-control'),
	navigateLeft: clickable('.left-control'),
	navigateRightDisabled: hasClass('disabled', '.right-control'),
	navigateLeftDisabled: hasClass('disabled', '.left-control'),
	getChevronLeft() {
		let el = document.querySelector('.chevron-list');
    return el?.style?.left;
  },
  list: collection('.chevron-state')
});
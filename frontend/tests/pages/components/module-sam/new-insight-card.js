import { create, text, isPresent, isVisible, collection, triggerable, hasClass, clickable } from 'ember-cli-page-object';

const card_heading = '.overview-list-display-heading';
const card_body = '.overview-list-display-body';
const footer_button = '.overview-list-display-footer-button';
const carousel_button = '.carousel-button';

export default create({
	heading: text(card_heading),
	isBodyLoading: isPresent('svg.in-progress'),
	footerButtonText: text(footer_button),
	bodyText: text(card_body),
	carouselCollection: collection(`${carousel_button}`, {
		hasSelected: hasClass('selected')
	}),
	footerButtonClick: clickable(footer_button),
	tooltipIsVisible: isVisible('.ember-tooltip'),
	triggerMouseover: triggerable('mouseover', '.overview-list-display')
});

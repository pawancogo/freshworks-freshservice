import { clickable, create, isVisible, triggerable, hasClass } from 'ember-cli-page-object';

const SELECTORS = {
	PREV_BTN: '[data-test-id=item-prev-btn]',
	NEXT_BTN: '[data-test-id=item-next-btn]'
}

export default create({
	actions: {
		SELECTORS: SELECTORS,
		prevItemBtnExist: isVisible(SELECTORS.PREV_BTN),
		nextItemBtnExist: isVisible(SELECTORS.NEXT_BTN),
		isPrevHoverTooltipVisible: isVisible('.nav-tooltip prev'),
		isNextHoverTooltipVisible: isVisible('.nav-tooltip next'),

		clickPrevItemBtn: clickable(SELECTORS.PREV_BTN),
		clickNextItemBtn: clickable(SELECTORS.NEXT_BTN),

		isPrevBtnDisabled: hasClass('disabled', SELECTORS.PREV_BTN),
		isNextBtnDisabled: hasClass('disabled', SELECTORS.NEXT_BTN),

		showPrevHoverTooltip: triggerable('mouseover', SELECTORS.PREV_BTN),
		showNextHoverTooltip: triggerable('mouseover', SELECTORS.NEXT_BTN)		
	}
});

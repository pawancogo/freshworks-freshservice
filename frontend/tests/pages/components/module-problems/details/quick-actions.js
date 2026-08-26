import { clickable, create, isVisible, count, triggerable } from 'ember-cli-page-object';

const SELECTORS = {
	ADD_TIME_BTN: '[data-test-id="problem-quick-action-add-time-btn"]',
	QUICK_UPDATE_BTN: '[data-test-id="problem-quick-action-update-trigger"]',
	MORE_BTN: '[data-test-id="problem-quick-action-more-trigger"]',
	CLOSE_BTN: '[data-test-id="problem-quick-action-close-btn"]',
	MOVE_BTN: '[data-test-id="problem-quick-action-move-ws-btn"]',
	PROBLEM_CAUSE_BTN: '[data-test-id="quick-update-problem_cause"]',
	PROBLEM_IMPACT_BTN: '[data-test-id="quick-update-problem_impact"]',
	PROBLEM_SYMPTOM_BTN: '[data-test-id="quick-update-problem_symptom"]',
	PERMANENT_SOLUTION_BTN: '[data-test-id="quick-update-permanent-solution"]',
	WORKAROUND_BTN: '[data-test-id="quick-update-workaround"]',
}

export default create({
	quickActions: {
		SELECTORS: SELECTORS,
		exists: isVisible('[data-test-id="problem-quick-actions-bar"]'),
		watcherActionExist: isVisible('[data-test-id="entity-toggle-watcher"]'),
		editActionExist: isVisible('[data-test-id="btn-edit-problems"]'),
		associateActionExist: isVisible('[data-test-id="problem-quick-action-associate-btn"]'),
		updateActionExist: isVisible('[data-test-id="problem-quick-action-update-dropdown"]'),
		moreActionExist: isVisible('[data-test-id="problem-quick-action-more-dropdown"]'),
		closeActionExist: isVisible('[data-test-id="problem-quick-action-close-btn"]'),
		moveActionExist: isVisible(SELECTORS.MOVE_BTN),
		deleteActionExist: isVisible('[data-test-id="problem-quick-action-delete-btn"]'),
		addTimeActionExist: isVisible(SELECTORS.ADD_TIME_BTN),
		restoreActionExist: isVisible('[data-test-id="problem-quick-action-restore-btn"]'),
		deleteForeverActionExist: isVisible('[data-test-id="problem-quick-action-delete-forever-btn"]'),

		deleteConfirmModalExist: isVisible('[data-test-id="module-delete-confirm-modal"]'),

		clickAddTimeBtn: clickable(SELECTORS.ADD_TIME_BTN),
		clickDeleteBtn: clickable('[data-test-id="problem-quick-action-delete-btn"]'),
		clickCloseBtn: clickable(SELECTORS.CLOSE_BTN),
		clickMoveBtn: clickable(SELECTORS.MOVE_BTN),
		clickRestoreBtn: clickable('[data-test-id="problem-quick-action-restore-btn"]'),
		clickDeleteForeverBtn: clickable('[data-test-id="problem-quick-action-delete-forever-btn"]'),
		clickMoreBtn: clickable(SELECTORS.MORE_BTN),
		moreDropdownItemsCount: count('[data-test-id="problem-quick-action-more-dropdown"] [role="menuitem"]'),
		
		clickUpdateBtn: clickable(SELECTORS.QUICK_UPDATE_BTN),
		clickProblemCauseUpdate: clickable(SELECTORS.PROBLEM_CAUSE_BTN),
		clickProblemImpactUpdate: clickable(SELECTORS.PROBLEM_IMPACT_BTN),
		clickProblemSymptomUpdate: clickable(SELECTORS.PROBLEM_SYMPTOM_BTN),
		clickPermanentSolutionBtn: clickable(SELECTORS.PERMANENT_SOLUTION_BTN),
		clickWorkaroundBtn: clickable(SELECTORS.WORKAROUND_BTN),
		hoverStartPermanentBtn: triggerable('mouseenter', `${SELECTORS.PERMANENT_SOLUTION_BTN} .tooltip-fullwidth-wrapper`),
		hoverStartWorkaroundBtn: triggerable('mouseenter', `${SELECTORS.WORKAROUND_BTN} .tooltip-fullwidth-wrapper`),
		updateDropdownItemsCount: count('[data-test-id="problem-quick-action-update-dropdown"] [role="menuitem"]')
	}
});

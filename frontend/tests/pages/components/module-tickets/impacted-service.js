import { create, count, isVisible, is, clickable } from 'ember-cli-page-object';

const SELECTORS = {
	IMPACTED_SERVICE: '.module-impacted-service-wrapper .impacted-service-container',
	EMPTY_IMPACTED_SERVICE: '.module-impacted-service-wrapper .empty-states',
	ADD_IMPACTED_SERVICE: '.module-impacted-service-wrapper .associate-service-btn',
	REMOVE_IMPACTED_SERVICE: '.module-impacted-service-wrapper [data-test-id=remove-service]',
	EMPTY_STATE: '.module-impacted-service-wrapper .impacted-service-empty-state'
};

export default create({
	//count
	impactedServiceCount: count(SELECTORS.IMPACTED_SERVICE),

	//isVisible
	emptyService: isVisible(SELECTORS.EMPTY_IMPACTED_SERVICE),
	impactedService: isVisible(SELECTORS.IMPACTED_SERVICE),
	emptyStateVisible:  isVisible(SELECTORS.EMPTY_STATE),
	reAnalyzeImpactServiceVisible: isVisible('[data-test-id=reanalyze-impacted-service]'),

	//clickable
	addImpactedService: clickable(SELECTORS.ADD_IMPACTED_SERVICE),
	removeImpactedService: clickable(SELECTORS.REMOVE_IMPACTED_SERVICE),
	reAnalyzeImpactService: clickable('[data-test-id=reanalyze-impacted-service]'),

	isRemoveAssociatedServiceBtnDisabled: is(':disabled', '[data-test-id="remove-service"]')
});

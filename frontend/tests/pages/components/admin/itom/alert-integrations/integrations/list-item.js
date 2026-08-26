import {
	create,
	isPresent,
	clickable,
	property,
	collection,
	text,
	isVisible,
	hasClass,
} from 'ember-cli-page-object';

export const SELECTORS = {
	integrationItemsListContainer: '[data-test-container="integration-list"]',
	integrationLists: '[data-test-list="integration"]',
	editIntegrationBtn: '[data-test-btn="edit-integration"]',
	confirmModalContainer: '.ember-modal-dialog',
	confirmModalSubmitBtn: '[data-test-id="modal-submit"]',
	confirmModalCancelBtn: '[data-test-id="modal-cancel"]',
	alertsLink: '.meta',
	toggleIntegrationAccordion: '.toggle-icon',
	newIntegrationBanner: '.alert-banner',
	accordion: '.ui-accordion-item',
	accordionExpanded: 'ui-accordion-item-expanded'
};

export default create({
	integrationListContainer: {
		scope: SELECTORS.integrationItemsListContainer,
		integrations: collection(SELECTORS.integrationLists, {
			clickEditIntegrationBtn: clickable(SELECTORS.editIntegrationBtn),
			isEditIntegrationBtnPresent: isPresent(SELECTORS.editIntegrationBtn),
			clickToggleSwitch: clickable('input'),
			isChecked: property('checked', 'input'),
			alertsLinkContent: text(SELECTORS.alertsLink),
			accordion: {
				scope: SELECTORS.accordion,
				isAccordionExpanded: hasClass(SELECTORS.accordionExpanded, ''),
				toggleAccordion: clickable(SELECTORS.toggleIntegrationAccordion),
			},
			newIntegrationBanner: {
				scope: SELECTORS.newIntegrationBanner,
				title: text('h2'),
			},
			isBannerNextStepVisible: isVisible(SELECTORS.bannerNextStepContainer)
		}),
	},
	isConfirmModalContainerPresent: isPresent(SELECTORS.confirmModalContainer),
	clickConfirmModalSubmitBtn: clickable(SELECTORS.confirmModalSubmitBtn),
	clickConfirmModalCancelBtn: clickable(SELECTORS.confirmModalCancelBtn),
});

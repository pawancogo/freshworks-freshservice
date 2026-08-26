import {
	create,
	text,
	collection,
	fillable
} from 'ember-cli-page-object';

export const SELECTORS = {
	SOURCES_PAGE_CONTAINER: '.alerts_admin_itom_alert_integrations_source_list',
	SOURCE_CARDS_CONTAINER: '.integration-list-container',
	SOURCE_CARD_CONTAINER: '.cards-container',
	SOURCE_CARD: '.mini-card',
	VIEW_MORE_BTN: '.view-more-toggle',
	SEARCH_INTEGRATION: '.search-input-wrapper input',
	SEARCH_CLEAR_BTN: '[data-test-id="clear-search"]',
	BACK_BTN: '.back-btn',
	CREATE_NEW_INTEGRATION_BTN: '.webhook-integration-font'
}

export default create({
	sourceTitle: {
		scope: SELECTORS.SOURCES_PAGE_CONTAINER,
		title: text('.title')
	},
	sourceCategoriesContainer: {
		scope: SELECTORS.SOURCE_CARDS_CONTAINER,
		categories: collection(SELECTORS.SOURCE_CARD_CONTAINER, {
			sources: collection(SELECTORS.SOURCE_CARD),

		})
	},
	viewMoreBtn: {
		scope: SELECTORS.VIEW_MORE_BTN,
	},
	searchIntegrationBox: {
		scope: SELECTORS.SEARCH_INTEGRATION,
		enterIntegrationInput: fillable()
	},
	clearSearchBtn: {
		scope: SELECTORS.SEARCH_CLEAR_BTN,
	},
	backBtn: {
		scope: SELECTORS.BACK_BTN,
	},
	createNewIntegrationBtn: {
		scope: SELECTORS.CREATE_NEW_INTEGRATION_BTN,
	}
});

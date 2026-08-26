import {
  create,
  isPresent,
  collection,
  clickable,
	attribute,
  hasClass
} from 'ember-cli-page-object';


export const SELECTORS ={
  integrationListContainer:'[data-test-container="integrations-list"]',
  integrationLists: '[data-test-list="integration"]',
  noIntegrationsFound:'[data-test-id="no-integrations"]',
  editIntegrationBtn: '[data-test-btn="edit-integration"]',
  paginationNextBtn: '[data-test-id="next-btn"]',
  ticketTypeDisabledBanner:'.ember-alert-info',
  addIntegrationBtn : '.add-integration-btn',
}


export default create({
	isNoIntegrationsFoundPresent : isPresent(SELECTORS.noIntegrationsFound),
	clickPaginationNextBtn: clickable(SELECTORS.paginationNextBtn),
	integrationListContainer: {
		scope: SELECTORS.integrationListContainer,
		integrations: collection(SELECTORS.integrationLists, {
			clickEditIntegrationBtn: clickable(SELECTORS.editIntegrationBtn),
		}),
	},
	ticketTypeDisabledBanner: {
		scope: SELECTORS.ticketTypeDisabledBanner,
	},
	addIntegrationBtn:{
		scope: SELECTORS.addIntegrationBtn,
		isDisabled:hasClass('disabled',''),
		URL: attribute('href')
	},
});

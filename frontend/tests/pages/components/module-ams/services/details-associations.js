import { create, count, isVisible } from 'ember-cli-page-object';

const SELECTORS = {
	SERVICE_ASSOCIATED_CHANGE: '.service-associations-change .itom-associations-tab-container .itom-associated-change-list',
	SERVICE_ASSOCIATED_CHANGE_DETAILS: '.service-associations-change .itom-associations-tab-container .itom-associated-change-list .change-details',
	SERVICE_NO_ASSOCIATED_CHANGE: '.service-associations-change .empty-states'
};

export default create({
	//count
	associatedChange: count(SELECTORS.SERVICE_ASSOCIATED_CHANGE),

	//isVisible
	emptyChangeState: isVisible(SELECTORS.SERVICE_NO_ASSOCIATED_CHANGE),
	isAssociatedChangeVisible: isVisible(SELECTORS.SERVICE_ASSOCIATED_CHANGE_DETAILS)
});

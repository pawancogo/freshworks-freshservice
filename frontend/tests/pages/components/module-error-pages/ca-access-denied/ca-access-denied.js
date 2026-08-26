import { create, isVisible, attribute } from 'ember-cli-page-object';

export default create({
	accessDeniedPageContainer: isVisible('[data-test-id="ca-access-denied"]'),
	connectorAppsRouteLink : attribute('href', '[data-test-id="ca-access-denied"] a'),
});

import { create, isVisible } from 'ember-cli-page-object';

export default create({
	globalWorkspace: isVisible('[data-test-id="global-workspace"]'),
	customWorkspace: isVisible('[data-test-id="custom-workspace"]'),
	adminLink: isVisible('[data-test-id="admin-link"]')
});

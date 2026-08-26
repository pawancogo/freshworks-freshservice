import { create, isVisible } from 'ember-cli-page-object';

export default create({
	workspaceLogo: isVisible('[data-test-id="ws-logo"]'),
	workspaceName: isVisible('[data-test-id="ws-name"]')
});

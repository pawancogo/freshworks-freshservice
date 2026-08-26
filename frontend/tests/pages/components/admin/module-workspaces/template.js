import { create, isVisible } from 'ember-cli-page-object';

export default create({
	templateLogo : isVisible('[data-test-id="template-ws-logo"]'),
	templateName : isVisible('[data-test-id="template-ws-name"]'),
	templateDescription : isVisible('[data-test-id="template-ws-description"]')
});

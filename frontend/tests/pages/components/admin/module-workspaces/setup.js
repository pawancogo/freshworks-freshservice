import { create, count, clickable } from 'ember-cli-page-object';

export default create({
	predefinedWSCount : count('[data-test-id="predefined-workspaces"] button'),
	itWsBtn: clickable('button[data-test-id="it"]')
});

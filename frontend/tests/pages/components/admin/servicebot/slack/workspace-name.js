import {
	create, isVisible
} from 'ember-cli-page-object';

const SELECTORS = {
	WORKSPACE_NAME: '[data-test-id="workspace-name-container"]'
}

export default create({
	isVisible: isVisible(SELECTORS.WORKSPACE_NAME)
});

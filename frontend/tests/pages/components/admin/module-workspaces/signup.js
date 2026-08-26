import { create, count, clickable } from 'ember-cli-page-object';

export default create({
	workspaceAccountModeCount : count('[data-test-id="account-mode-container"] button.btn-secondary'),
	workspaceOrgServiceBtn : clickable('[data-test-id="org-service"]'),
	workspaceClientServiceBtn : clickable('[data-test-id="client-service"]'),
	workspaceClientOrgServiceBtn : clickable('[data-test-id="client-org-service"]')
});

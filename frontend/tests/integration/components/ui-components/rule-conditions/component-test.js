import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const TEST_ACCOUNT = {
	showFreddyAIRoles: true,
	accountData: { sandbox_account: true, im_sandbox: true },
	freddyCopilotLicenseCount: 3,
	freddyCopilotUsedLicenseCount: 3,
	subscription: { subscription_url: 'http://test' },
};

const NOT_SANDBOX_ACCOUNT = {
	showFreddyAIRoles: true,
	accountData: { sandbox_account: false, im_sandbox: false },
	freddyCopilotLicenseCount: 3,
	freddyCopilotUsedLicenseCount: 3,
	subscription: { subscription_url: 'http://test' },
};
module('Integration | Component | ui-components/rule-conditions', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	hooks.beforeEach(async function () {
		stubCurrentUser();
	});

	test('Should show showFreddyCopilotLicenseExhaustedText with sandbox account when license is exhausted', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		this.addCondition = () => {return true};
		await render(hbs`<UiComponents::RuleConditions
			@showFreddyCopilotLicenseExhaustedText = {{true}}
			@addCondition = {{this.addCondition}}
			@disableAdd = {{false}}
			@classes = "rule-container-no-background"
			@addButtonText 	= {{t "fs.ams.rules.add_action"}}
		/>`);
		assert.dom('[data-test-id="freddy-exhausted-text"]').exists().hasText(this.intl.t('fs.workspaces.freddy_copilot_ai_all_used_licenses', {total_license_count: 3}), 'Showing Correct Text when acount is Sandbox for exhausted freddy license');
	});
	
	test('Should show showFreddyCopilotLicenseExhaustedText with no sandbox account when license is exhausted', async function(assert) {
		stubCurrentAccount(NOT_SANDBOX_ACCOUNT);
		this.addCondition = () => {return true};
		await render(hbs`<UiComponents::RuleConditions
			@showFreddyCopilotLicenseExhaustedText = {{true}}
			@addCondition = {{this.addCondition}}
			@disableAdd = {{false}}
			@classes = "rule-container-no-background"
			@addButtonText 	= {{t "fs.ams.rules.add_action"}}
		/>`);
		assert.dom('[data-test-id="freddy-exhausted-text"]').exists().hasText(this.intl.t('fs.workspaces.freddy_ai_all_used_licenses', {total_license_count: 3, subscription_url: 'http://test'}), 'Showing Correct Text when acount is not Sandbox for exhausted freddy license');
	});
	
});

import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ConfigsPage from 'freshservice/tests/pages/components/admin/freddy-configs';

const STUB_ACCOUNT = {
	temp_features: ['itsm_irp_agent_skills'],
	features: ["skill_based_routing"],
	overrideAccountAttribute: () => { }
};

const MOCK_SKILL_CONFIG = {
	name: 'agent_skills',
	toggleStateComponentPath: 'admin/freddy-configs/configs/skill-toggle-state'
};

module('Integration | Component | admin/freddy-configs/configs/skill-toggle-state', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount(STUB_ACCOUNT);
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentAccount.accountData = { 'freddy_configs': {}};
		this.set('config', MOCK_SKILL_CONFIG);
	});

	test('Should render skill freddy feature section', async function (assert) {
		await render(hbs`
      <Admin::FreddyConfigs::Configs::SkillToggleState
        @config={{this.config}}
        @configName={{this.config.name}}
      />
    `);

		assert.ok(ConfigsPage.configState.isToggleVisible, 'it should show toggle');
		assert.notOk(ConfigsPage.configState.isToggleDisabled, 'it should not disable toggle');
	});

	test('Should show confirmation modal when enabling the skill feature by toggle on', async function (assert) {
		this.currentAccount.accountData = { 'freddy_configs': { "freddy_agent_skill_state": 'IN_PROGRESS', "freddy_agent_skill_enabled": false } };
		this.currentAccount.freddyAgentSkillState = 'IN_PROGRESS';
		this.currentAccount.isFreddyAgentSkillEnabled = false;
		await render(hbs`
      <Admin::FreddyConfigs::Configs::SkillToggleState
        @config={{this.config}}
        @configName={{this.config.name}}
      />
    `);

		await click('.section-toogle');

		assert.ok(ConfigsPage.isConfirmationModalVisible, 'it should show confirmation modal');
	});

	test('Should show info message when skill state migration in progress', async function (assert) {
		this.currentAccount.accountData = { 'freddy_configs': { "freddy_agent_skill_state": 'IN_PROGRESS', "freddy_agent_skill_enabled": true } };
		this.currentAccount.freddyAgentSkillState = 'IN_PROGRESS';
		this.currentAccount.isFreddyAgentSkillEnabled = true;
		await render(hbs`
      <Admin::FreddyConfigs::Configs::SkillToggleState
        @config={{this.config}}
        @configName={{this.config.name}}
      />
    `);
		assert.ok(ConfigsPage.configState.isToggleDisabled, 'it should disable toggle');
		assert.ok(ConfigsPage.isMigrationMessageVisible, 'it should show migration message');
	});

	test('Should show info message when skill state is not eligible', async function (assert) {
		this.currentAccount.accountData = { 'freddy_configs': { "freddy_agent_skill_state": 'NOT_ELIGIBLE', "freddy_agent_skill_enabled": true } };
		this.currentAccount.freddyAgentSkillState = 'NOT_ELIGIBLE';

		await render(hbs`
      <Admin::FreddyConfigs::Configs::SkillToggleState
        @config={{this.config}}
        @configName={{this.config.name}}
      />
    `);

		assert.ok(ConfigsPage.isNotEligibleMessageVisible, 'it should show info message');
	});

	test('Should toggle off skill feature on canceling the confirmation modal', async function (assert) {
		this.currentAccount.accountData = { 'freddy_configs': { "freddy_agent_skill_state": 'IN_PROGRESS', "freddy_agent_skill_enabled": false } };
		this.currentAccount.freddyAgentSkillState = 'IN_PROGRESS';
		this.currentAccount.isFreddyAgentSkillEnabled = false;
		await render(hbs`
			<Admin::FreddyConfigs::Configs::SkillToggleState
				@config={{this.config}}
				@configName={{this.config.name}}
			/>
		`);
		assert.notOk(ConfigsPage.configState.isToggledOn, 'it should be toggled off');
		await click('.section-toogle');

		assert.ok(ConfigsPage.isConfirmationModalVisible, 'it should show confirmation modal');
		await click('[data-test-id="modal-cancel"]');
		assert.notOk(ConfigsPage.isConfirmationModalVisible, 'modal should be closed after cancel');
		assert.notOk(ConfigsPage.configState.isToggledOn, 'toggle should revert to off after cancel');
	});

	test('should toggle on skill feature when enabling the confirmation modal', async function (assert) {
		this.currentAccount.accountData = { 'freddy_configs': { "freddy_agent_skill_state": 'IN_PROGRESS', "freddy_agent_skill_enabled": false } };
		this.currentAccount.freddyAgentSkillState = 'IN_PROGRESS';
		this.currentAccount.isFreddyAgentSkillEnabled = false;
		await render(hbs`
      <Admin::FreddyConfigs::Configs::SkillToggleState
        @config={{this.config}}
        @configName={{this.config.name}}
      />
    `);

		await click('.section-toogle');

		assert.ok(ConfigsPage.isConfirmationModalVisible, 'it should show confirmation modal');
		await click('[data-test-id="modal-submit"]');
		assert.notOk(ConfigsPage.isConfirmationModalVisible, 'modal should be closed after cancel');
		assert.ok(ConfigsPage.configState.isToggledOn, 'toggle should be on after confirm');
	});

	test('should not disable toggle once migration state is completed', async function (assert) {
		this.currentAccount.accountData = { 'freddy_configs': { "freddy_agent_skill_state": 'COMPLETED', "freddy_agent_skill_enabled": true } };
		this.currentAccount.freddyAgentSkillState = 'COMPLETED';
		this.currentAccount.isFreddyAgentSkillEnabled = true;
		await render(hbs`
	  <Admin::FreddyConfigs::Configs::SkillToggleState
		@config={{this.config}}
		@configName={{this.config.name}}
	  />
	`);
		assert.notOk(ConfigsPage.configState.isToggleDisabled, 'it should not disable toggle');
		
		await click('.section-toogle');

		assert.notOk(ConfigsPage.isConfirmationModalVisible, 'it should not show confirmation modal');
		assert.notOk(ConfigsPage.configState.isToggledOn, 'it should be toggled off');

	});
});
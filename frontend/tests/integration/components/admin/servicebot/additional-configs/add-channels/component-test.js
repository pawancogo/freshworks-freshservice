import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import MSteams from 'freshservice/tests/pages/components/admin/servicebot/msteams';
import AddChannelsModal from 'freshservice/tests/pages/components/admin/servicebot/msteams/add-channels';
import settingsPageData from 'freshservice/mirage/fixtures/service_bot/settings-page';
import { A } from '@ember/array';

module('Integration | Component | admin/servicebot/additional-configs/add-channels', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

	function renderComponent(){
		return render(hbs`
			<Admin::Servicebot::AdditionalConfigs::AddChannels
				@model = {{this.model}}
				@appName= {{this.appName}}
				@showAddChannelsModal={{this.showAddChannelsModal}}
				@toggleAddChannelsModal={{this.toggleAddChannelsModal}}
			/>
		`)
	}

	hooks.beforeEach(function(){
		this.model = A(settingsPageData).findBy('name', 'msteams');
		this.model.msteams_rsc_supported = true;
		this.appName = 'Microsoft Teams'
		stubCurrentAccount({
			accountData: {
				multiturn_support_in_slack_channel: false,
				va_summarize_enabled: false
			},
			temp_features: ['mee_legacy_va_migrate']
		});
		this.apiData = this.model.feature_configs.find(config => config.name === 'virtual_agent').configs;
		this.apiData.opt_for_advance_va = true;
		
		this.set('showAddChannelsModal', false);
		this.set('toggleAddChannelsModal', () => {
			this.set('showAddChannelsModal', true);
		});
	});

  test('it should render add channels modal when add channel button is clicked', async function(assert) {
    await renderComponent();
		assert.notOk(AddChannelsModal.isVisible, 'add channels modal should not be visible initially');
		await MSteams.settingsPage.addChannels.button.click();
		assert.ok(AddChannelsModal.isVisible, 'should render add channels modal');
  });

	test('it should disable add channels button and show tooltip on hover when msteams_rsc_supported is not true', async function(assert) {
		this.model.msteams_rsc_supported = false;
    await renderComponent();
		assert.ok(MSteams.settingsPage.addChannels.button.isDisabled, 'add channels modal should not be visible initially');
		await MSteams.settingsPage.addChannels.button.hover();
		await settled();

		const tooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
		assert.ok(tooltipElement, 'should show tooltip on hover');
		assert.equal(
			tooltipElement.textContent.trim(),
			this.intl.t('fs.servicebot.add_channels_disabled_reason', {appName: 'Microsoft Teams'}), 
			'should show expected message on tooltip'
		);
  });

	test('it should disable add channels button and show tooltip on hover', async function(assert) {
		this.appName = 'Slack'
		await renderComponent();
		assert.ok(MSteams.settingsPage.addChannels.button.isDisabled, 'add channels modal should not be visible initially');
  });
});

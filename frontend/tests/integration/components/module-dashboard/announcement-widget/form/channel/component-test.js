import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { AUDIENCE_STRINGS } from 'freshservice/constants/dashboard/announcement-widget';
import ChannelPage from 'freshservice/tests/pages/components/module-dashboard/announcement-widget/form/channel';

module('Integration | Component | module-dashboard/announcement-widget/form/channel', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount({ temp_features: ["servicebot_announcements"] });

		const store = this.owner.lookup('service:store');
		this.set('model', store.createRecord('announcement'));
		this.currentUser = this.owner.lookup('service:current-user');
		this.currentAccount = this.owner.lookup('service:current-user');

		this.set('loadFormDependencies', {
			lastPerformed: {
				isFinished: true, // Ensure the task is finished
			},
		});
	});

	hooks.afterEach(function() {
		this.model.destroy();
	});

  test('it renders', async function(assert) {
		await render(hbs`
			<div id="announcement-actions"></div>
			<ModuleDashboard::AnnouncementWidget::Form::Channel @model={{this.model}} />
		`);

		assert.ok(ChannelPage.title.isVisible, 'The title is rendered');
		assert.ok(ChannelPage.description.isVisible, 'The description is rendered');
	});

	test('it should display all audience checkbox when visibility is set to none', async function(assert) {
		// Set visibility to 'none'
		this.set('model.visibility', AUDIENCE_STRINGS.NONE);
		this.set('model.sendEmail', true);

		await render(hbs`
			<div id="announcement-actions"></div>
			<ModuleDashboard::AnnouncementWidget::Form::Channel
				@model={{this.model}}
				@loadFormDependencies={{this.loadFormDependencies}}
			/>
		`);

		assert.ok(ChannelPage.audienceCheckbox.isVisible, 'The checkbox should be visible');
	});

	test('it should display all audience checkbox when visibility is not none', async function(assert) {
		// Set visibility to something other than 'none'
		this.set('model.visibility', AUDIENCE_STRINGS.AGENTS_ONLY); // or any other value
		this.set('model.sendEmail', true);

		await render(hbs`
			<div id="announcement-actions"></div>
			<ModuleDashboard::AnnouncementWidget::Form::Channel @model={{this.model}} />
		`);

		assert.ok(ChannelPage.audienceCheckbox.isVisible, 'The checkbox should be visible');
	});

	module('multi-slack workspace', function(hooks){
		setupMirage(hooks);

		function overrideChanneUserRoute(server) {
			server.get(`/api/_/servicebot/channel-user`, (schema) => {
				const channelUser = schema.db.channelUsers?.[0];
				return channelUser;
			});
		}

		hooks.beforeEach(function(){
			this.server.create('channel-user');
			overrideChanneUserRoute(this.server);

			const workspaces = this.server.createList('slack-workspace', 2);

			workspaces.forEach(workspace=>{
				this.server.createList('channel-group', 2, {workspaceId: workspace.id});
			});

			this.currentAccount = stubCurrentAccount({
				installedApps: { service_bot_slack: true }
			});
			this.currentAccount = this.owner.lookup('service:current-account');
			this.set('model.visibility', AUDIENCE_STRINGS.NONE);
			this.set('model.additionalConfig', {slack: {enabled: true}});
		});

		hooks.afterEach(function(){
			this.server.db.channelUsers.remove()
			this.server.db.slackWorkspaces.remove()
			this.server.db.channelGroups.remove()
		})

		test('it should display workspace field', async function (assert) {
			await render(hbs`
				<div id="announcement-actions"></div>
				<ModuleDashboard::AnnouncementWidget::Form::Channel @model={{this.model}} />
			`);

			assert.ok(ChannelPage.slackConfig.workspaceDropdown.isVisible, 'should render workspace dropdown');
			await ChannelPage.slackConfig.workspaceDropdown.click();
			await settled();
			assert.equal(ChannelPage.slackConfig.workspaceDropdown.options.length, 2, 'should render 2 workspace options');
		});

		test('it should fetch slack groups on selecting workspace field', async function (assert) {
			await render(hbs`
				<div id="announcement-actions"></div>
				<ModuleDashboard::AnnouncementWidget::Form::Channel @model={{this.model}} />
			`);

			await ChannelPage.slackConfig.groupsDropdown.click();

			assert.equal(ChannelPage.slackConfig.groupsDropdown.options.length, 1, 'should render groups dropdown with 1 option');

			assert.equal(ChannelPage.slackConfig.groupsDropdown.options[0].text, 't:fs.common.no_results_found:()', 'should render "no results found" option ');

			await ChannelPage.slackConfig.workspaceDropdown.click();

			let workspaceOption = ChannelPage.slackConfig.workspaceDropdown.options[0];
			await workspaceOption.click();

			await settled();

			await ChannelPage.slackConfig.groupsDropdown.click();

			assert.equal(ChannelPage.slackConfig.groupsDropdown.options.length, 2, 'should render respective group options');
		});

		test('it should enable publish options on selecting slack groups', async function (assert) {
			await render(hbs`
				<div id="announcement-actions"></div>
				<ModuleDashboard::AnnouncementWidget::Form::Channel @model={{this.model}} />
			`);

			await ChannelPage.slackConfig.workspaceDropdown.click();

			let workspaceOption = ChannelPage.slackConfig.workspaceDropdown.options[0];
			await workspaceOption.click();

			await settled();

			let publishOptions = ChannelPage.slackConfig.publishType.options;

			let disabledPublishOptions = ChannelPage.slackConfig.publishType.options.filterBy('isDisabled', true);

			assert.equal(publishOptions.length, disabledPublishOptions.length, 'should disable publish options when slack groups is not selected');

			await ChannelPage.slackConfig.groupsDropdown.click();

			let groupsOption = ChannelPage.slackConfig.groupsDropdown.options[0];
			await groupsOption.click();

			publishOptions = ChannelPage.slackConfig.publishType.options;

			let enabledPublishOptions = ChannelPage.slackConfig.publishType.options.filterBy('isDisabled', false);

			assert.equal(publishOptions.length, enabledPublishOptions.length, 'should enable publish options when slack groups is selected');
		});
	})

	module('MSP Account - Announcement: channel form', function(hooks) {
		hooks.beforeEach(async function () {
			stubCurrentAccount({
				msp: true,
				isMultiWorkspaceMode: true
			});
		});

		test('MSP_ENV: it should not display slack fields and able to select other channel options', async function(assert) {
			await render(hbs`
				<div id="announcement-actions"></div>
				<ModuleDashboard::AnnouncementWidget::Form::Channel @model={{this.model}} />
			`);

			assert.notOk(ChannelPage.slackConfig.isVisible, 'The slack config should not be visible');
			await ChannelPage.email.input.click();
			assert.ok(ChannelPage.audienceCheckbox.isVisible, 'The audience checkbox is visible');
			await ChannelPage.audienceCheckbox.input.click();
			assert.notOk(ChannelPage.audienceCheckbox.input.checked, 'email channel options is not selected');
		});
	});
});

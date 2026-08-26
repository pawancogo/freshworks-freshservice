import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import page from 'freshservice/tests/pages/components/admin/servicebot/settings/controlled-rollout/channel';
import { module, test } from 'qunit';
import sinon from 'sinon';

module(
	'Integration | Component | admin/servicebot/settings-page/controlled-rollout/channel',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);

		const CHANNEL_NAME = 'Channel';
		const CHANNEL_ID = '1234';
		const WORKSPACE = 'workspace';
		const SLACK_APP_NAME = 'slack';
		const SLACK_URL = `https://${WORKSPACE}.slack.com/archives/${CHANNEL_ID}`;
		const TEAMS_TENANT_ID = 'tenant';
		const TEAMS_APP_NAME = 'msteams';
		const TEAMS_URL = `https://teams.microsoft.com/l/channel/${CHANNEL_NAME}/${CHANNEL_ID}?tenantId=${TEAMS_TENANT_ID}`;
		const TEST_USERS = [
			{
				id: 'req1',
				details: 'Requester 1 <requester_1@email.com>',
				value: 'Requester 1',
				email: 'requester_1@email.com',
				helpdesk_agent: false,
			}
		]

		function renderComponent() {
			return render(
				hbs`
					<Admin::Servicebot::SettingsPage::ControlledRollout::Channel 
						@appName={{this.appName}} 
						@channelName={{this.channelName}}
						@channelId={{this.channelId}}
						@workspaceName={{this.workspaceName}}
						@tenantId={{this.tenantId}}
						@onCreateTestChannel={{this.onCreateTestChannel}}
						@testUsers = {{this.testUsers}}
					/>
				`
			);
		}

		const sandbox = sinon.createSandbox();
		let windowOpenStub;

		hooks.beforeEach(() => (windowOpenStub = sandbox.stub(window, 'open')));
		hooks.afterEach(() => windowOpenStub.restore());

		test('Should render channel card with title & channel name for slack & teams', async function (assert) {
			assert.expect(4);

			const HEADING = this.intl.t(
				'fs.servicebot.controlled_rollout.channel.title'
			);

			this.channelName = CHANNEL_NAME;

			this.appName = SLACK_APP_NAME;
			await renderComponent();
			assert.equal(page.heading.text, HEADING, 'Heading rendered for slack');
			assert.equal(
				page.channelName.text,
				CHANNEL_NAME,
				'Channel shown for slack'
			);

			this.appName = TEAMS_APP_NAME;
			await renderComponent();
			assert.equal(page.heading.text, HEADING, 'Heading rendered for teams');
			assert.equal(
				page.channelName.text,
				CHANNEL_NAME,
				'Channel shown for teams'
			);
		});

		test('Should render slack section, with button linking to slack channel page, on click opens tab window', async function (assert) {
			assert.expect(1);

			this.appName = SLACK_APP_NAME;
			this.workspaceName = WORKSPACE;
			this.channelId = CHANNEL_ID;
			this.channelName = CHANNEL_NAME;

			await renderComponent();
			await page.channelLinkButton.click();

			assert.ok(
				windowOpenStub.calledWith(SLACK_URL, '_blank'),
				'Slack tab window opened on click with correct formulated URL'
			);
		});

		test('Should render msteams section, with button linking to teams channel page, on click opens tab window', async function (assert) {
			assert.expect(1);

			this.appName = TEAMS_APP_NAME;
			this.tenantId = TEAMS_TENANT_ID;
			this.channelId = CHANNEL_ID;
			this.channelName = CHANNEL_NAME;

			await renderComponent();
			await page.channelLinkButton.click();

			assert.ok(
				windowOpenStub.calledWith(TEAMS_URL, '_blank'),
				'Teams tab window opened on click with correct formulated URL'
			);
		});

		test('Should show create channel button if no channel name given & on click trigger callback', async function (assert) {
			assert.expect(2);

			this.testUsers = TEST_USERS;
			this.appName = SLACK_APP_NAME;
			this.channelName = null;
			this.onCreateTestChannel = sinon.spy();

			await renderComponent();
			await page.createButton.click();

			assert.ok(page.createButton.visible, 'Create button shown if no channel');
			assert.ok(this.onCreateTestChannel.calledOnce, 'Create callback called');
		});

		test('GChat: shows create space button text when no channel and triggers callback', async function (assert) {
			assert.expect(2);
			this.appName = 'gchat';
			this.channelName = null;
			this.onCreateTestChannel = sinon.spy();

			await renderComponent();
			const expectedText = this.intl.t('fs.gchat.controlled_rollout.channel.create_space');
			assert.dom('[data-test-id="create-channel-button"]').hasText(expectedText, 'Shows Create space text for gchat');
			await click('[data-test-id="create-channel-button"]');
			assert.ok(this.onCreateTestChannel.calledOnce, 'Create callback called for gchat');
		});

		test('GChat: shows channel name as plain text when channel present (not linkable)', async function (assert) {
			assert.expect(3);
			this.appName = 'gchat';
			this.channelId = CHANNEL_ID;
			this.channelName = CHANNEL_NAME;
			await renderComponent();
			assert
				.dom('button.testperiod-channel-button')
				.doesNotExist('G Chat does not use a clickable channel button');
			assert.dom('.testperiod-channel-name').hasText(CHANNEL_NAME, 'Channel name still shown');
			await page.channelLinkButton.click();
			assert.notOk(windowOpenStub.called, 'Click does not open Google Chat in a new tab');
		});
	}
);

import { A } from '@ember/array';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupRenderingTest } from 'ember-qunit';
import settingsPageData from 'freshservice/mirage/fixtures/service_bot/settings-page';
import settingsPageMultiWsData from 'freshservice/mirage/fixtures/service_bot/settings-page-multi-workspaces';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	getSinonContext,
	setupSinonSandbox
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ServicebotSettingsPage from 'freshservice/tests/pages/components/admin/servicebot/settings-page';
import usersChannelConfig from 'freshservice/tests/pages/components/admin/servicebot/settings/controlled-rollout/users-channel-config';
import toggleWithCard from 'freshservice/tests/pages/components/ui-components/toggle-with-card';
import { module, test } from 'qunit';

function renderComponent() {
	return render(hbs`
			<Admin::Servicebot::SettingsPage
				@appName={{this.appName}}
				@title={{t 'fs.msteams.servicebot_for_msteams'}}
				@model={{this.model}}
				@isFromInstallPage={{this.isSetup}}
				@resetSetupParams={{this.resetSetupParams}}
			/>
		`);
}

function runTests({ withWorkspaces }) {
	const page = ServicebotSettingsPage;

	const CHANNEL_NAME = 'Channel name';
	const CHANNEL_ID = 'Channel ID';
	const NAME = 'Name';
	const EMAIL = 'name@email.com';

	test('Should show test mode section if config has test mode on, with get started exception ${wsSuffix}', async function (assert) {
		assert.expect(3);

		if (!withWorkspaces) {
			this.model.feature_configs[0].configs.testing_mode = true;
		} else {
			this.model.workspaces[0].feature_configs[0].configs.testing_mode = true;
		}

		await renderComponent();

		assert.ok(page.testmode.launchall.isVisible, 'Launch prompt visible');
		assert.ok(page.testmode.setupUsers.isVisible, 'Get started visible');
		assert.notOk(
			page.testmode.channel.isVisible,
			'Create Channel section is not visible without users'
		);
	});

	test('Should update config api on click of launch to everyone and reload page on api return ${wsSuffix}', async function (assert) {
		assert.expect(3);
		if (!withWorkspaces) {
			this.model.feature_configs[0].configs.testing_mode = true;
		} else {
			this.model.workspaces[0].feature_configs[0].configs.testing_mode = true;
		}

		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = this.sinon.spy(fetchService, 'request');

		await renderComponent();
		await page.testmode.launchall.clickLaunchForAll();
		assert.ok(
			page.testmode.launchConfirmation.visible,
			'Confirmation modal shown'
		);

		await page.testmode.launchConfirmation.cancel();
		assert.notOk(
			page.testmode.launchConfirmation.visible,
			'Confirmation modal shown'
		);

		await page.testmode.launchall.clickLaunchForAll();
		await page.testmode.launchConfirmation.confirm();

		assert.ok(fetchSpy.calledOnce, 'Testing_mode update api called');
	});

	test('Should show channel button, if config has channel name ${wsSuffix}', async function (assert) {
		if (!withWorkspaces) {
			this.model.feature_configs[0].configs.testing_group = {
				channel_name: CHANNEL_NAME,
				channel_id: CHANNEL_ID,
				workspace_name: 'Fwbuzz',
				users: [{ id: 'id', name: 'Name', email: 'Email@email.com' }]
			};
		} else {
			this.model.workspaces[0].feature_configs[0].configs.testing_group = {
				channel_name: CHANNEL_NAME,
				channel_id: CHANNEL_ID,
				workspace_name: 'Fwbuzz',
				users: [{ id: 'id', name: 'Name', email: 'Email@email.com' }]
			};
		}

		await renderComponent();

		assert.ok(page.testmode.channel.isVisible, 'Channel section visible');
		assert.equal(
			page.testmode.channel.channelButton.text,
			CHANNEL_NAME,
			'Channel name shown'
		);
	});

	test('Should show users list, if config has list ${wsSuffix}', async function (assert) {
		if (!withWorkspaces) {
			this.model.feature_configs[0].configs.testing_group = {
				users: [{ id: '1', name: NAME, email: EMAIL }]
			};
		} else {
			this.model.workspaces[0].feature_configs[0].configs.testing_group = {
				users: [{ id: '1', name: NAME, email: EMAIL }]
			};
		}

		await renderComponent();

		assert.equal(
			page.testmode.usersList.card.name,
			NAME,
			'Name rendered in card'
		);
		assert.equal(
			page.testmode.usersList.card.email,
			EMAIL,
			'Name rendered in card'
		);
		assert.ok(
			page.testmode.usersList.card.avatar,
			'Avatar image rendered in card'
		);
	});

	test('Should show user search and channels section when clicks Get Started ${wsSuffix}', async function (assert) {
		if (!withWorkspaces) {
			this.model.feature_configs[0].configs.testing_group = {};
		} else {
			this.model.workspaces[0].feature_configs[0].configs.testing_group = {};
		}

		await renderComponent();

		await ServicebotSettingsPage.testmode.getStarted.click();

		assert.ok(
			usersChannelConfig.configModal.usersDropdown.isVisible,
			'User dropdown is rendered'
		);
		assert.ok(
			toggleWithCard.toggleWrapper.objectAt(0).toggleCard.isVisible,
			'Toggle wrapper is rendered'
		);
	});

	test('Should show user search when clicks Edit users button ${wsSuffix}', async function (assert) {
		if (!withWorkspaces) {
			this.model.feature_configs[0].configs.testing_group = {
				users: [{ id: '1', name: NAME, email: EMAIL }]
			};
		} else {
			this.model.workspaces[0].feature_configs[0].configs.testing_group = {
				users: [{ id: '1', name: NAME, email: EMAIL }]
			};
		}

		await renderComponent();

		await ServicebotSettingsPage.testmode.editUser.click();

		assert.ok(
			usersChannelConfig.configModal.usersDropdown.isVisible,
			'User dropdown is rendered'
		);
		assert.notOk(
			toggleWithCard.toggleWrapper.objectAt(0).toggleCard.isVisible,
			'Toggle wrapper is not rendered'
		);
	});

	test('Should show channel section when clicks Create channel button ${wsSuffix}', async function (assert) {
		if (!withWorkspaces) {
			this.model.feature_configs[0].configs.testing_group = {
				users: [{ id: '1', name: NAME, email: EMAIL }]
			};
		} else {
			this.model.workspaces[0].feature_configs[0].configs.testing_group = {
				users: [{ id: '1', name: NAME, email: EMAIL }]
			};
		}

		await renderComponent();

		await ServicebotSettingsPage.testmode.createChannel.click();

		assert.notOk(
			usersChannelConfig.configModal.usersDropdown.isVisible,
			'User dropdown is not rendered'
		);
		assert.ok(
			usersChannelConfig.channelFields.isVisible,
			'Channel section is rendered'
		);
	});

	test('Should hide user config modal when clicks close button ${wsSuffix}', async function (assert) {
		if (!withWorkspaces) {
			this.model.feature_configs[0].configs.testing_group = {};
		} else {
			this.model.workspaces[0].feature_configs[0].configs.testing_group = {};
		}

		await renderComponent();

		await ServicebotSettingsPage.testmode.getStarted.click();

		assert.ok(
			usersChannelConfig.configModal.isVisible,
			'Should open the user channels config modal'
		);

		await usersChannelConfig.configModal.cancelButton.click();
		await settled();
		assert.notOk(
			usersChannelConfig.configModal.isVisible,
			'Should close the user channels config modal'
		);
	});
}

module(
	'Integration | Component | admin/servicebot/settings-page/controlled-rollout',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			this.sinon = getSinonContext();
			stubCurrentAccount({
				subscription: { subscription_plan: 'Enterprise' },
				isSingleWsMode: false,
				currentWorkspaceId: 1,
			});

			this.model = A(settingsPageData).findBy('name', 'msteams');
			this.sinon = getSinonContext();

			this.appName = 'msteams';
			this.isSetup = false;
			this.resetSetupParams = () => {};
			this.model.feature_configs[0].configs.testing_mode = true;
		});

		runTests({ withWorkspaces: false });
		test('should open notification slider post install ${wsSuffix} - msteams', async function (assert) {
			assert.expect(1);
			this.isSetup = true;
			if(this.model.name === 'msteams') {
				this.appName = 'msteams';
			}
			await renderComponent();
			assert.ok(
				ServicebotSettingsPage.testmode.notificationsSlider.visible,
				'Slider opened for teams'
			);
		});
	}
);

module(
	'Integration | Component | admin/servicebot/settings-page/controlled-rollout/multi-workspaces',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			this.sinon = getSinonContext();
			stubCurrentAccount({
				subscription: { subscription_plan: 'Enterprise' },
				isSingleWsMode: false,
				currentWorkspaceId: 1,
				temp_features: []
			});

			this.model = A(settingsPageMultiWsData).findBy('name', 'slack');
			this.model.workspaces[0].feature_configs[0].configs.testing_mode = true;
			this.sinon = getSinonContext();

			this.appName = 'slack';
			this.isSetup = false;
			this.resetSetupParams = () => {};
		});

		runTests({ withWorkspaces: true });

		test('should open notification slider post install ${wsSuffix} - slack multi workspace', async function (assert) {
			assert.expect(1);
			this.isSetup = true;
			await renderComponent();
			assert.ok(
				ServicebotSettingsPage.testmode.notificationsSlider.visible,
				'Notifications Slider opened for slack'
			);
		});

		test('Should pass respective workspace id on click of launch to everyone', async function (assert) {

			this.model.workspaces[0].feature_configs[0].configs.testing_mode = true;

			//spy for update api with workspace id
			const updateConfigsSpy = this.sinon.stub().returns({});
			this.server.put(`/api/_/${this.appName}`, updateConfigsSpy);


			await renderComponent();

			//Click launch for all
			await ServicebotSettingsPage.testmode.launchall.clickLaunchForAll();
			await ServicebotSettingsPage.testmode.launchConfirmation.confirm();

			const updateCall = updateConfigsSpy.getCall(0);
			const requestBody = JSON.parse(updateCall.args[1].requestBody); //req body is passed as second argument
			assert.equal(requestBody.workspace_id, this.model.workspaces[0].id, 'should pass respective workspace id in update request');
		});
	}
);

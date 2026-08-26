import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import configuredAppCard from 'freshservice/tests/pages/components/admin/collaborate/configured-app-card';
import { ADMIN_CONFIG_URL, APP_LIST } from 'freshservice/constants/collaboration';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

const mockConfiguredApp = {
	...APP_LIST[1],
	enabled: true
};

const testCurrentAccount = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	temp_features: ['collab_import_and_meeting'],
	subscription: {
		subscription_plan: 'Enterprise'
	},
};

const ZOOM_APP = {...APP_LIST.find(app=>app.key==='zoom'), enabled: true};

const MS_TEAMS_UNIFIED_CONFIG_LINK = '/a/admin/msteams/settings';
const MS_TEAMS_REAUTH_LINK = '/integrations/msteams/oauth?app_upgrade=true';

module(
	'Integration | Component | Admin | Collaborate | ConfiguredAppCard',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		async function renderComponent(){
			return render(
				hbs`<Admin::Collaborate::ConfiguredAppCard
							@app={{this.app}}
						/>`
			);
		}

		hooks.beforeEach(function () {
			this.setProperties({
				app: JSON.parse(JSON.stringify(mockConfiguredApp)),
			});
		});

		test('Should show the msteams settings page link', async function (assert) {
	
			await renderComponent();
			assert.equal(
				configuredAppCard.viewConfigLink,
				'/a/admin/msteams/settings'
			);
		});

		test('Should show the slack settings page link', async function (assert) {
			this.app = {...APP_LIST.find(app=>app.key==='slack'), enabled: true}
			await renderComponent();
			assert.equal(
				configuredAppCard.viewConfigLink,
				'/a/admin/slack/settings'
			);
		});

		test('App Toggle - Should update the toggle value and get the success response', async function (assert) {
			this.app = ZOOM_APP;
			this.server.put(`api/_/${ADMIN_CONFIG_URL}`, {}, 200);
			const successToastrSpy = spyFlashMessage();
			await renderComponent();
			assert.equal(configuredAppCard.isAppEnabled, true);

			await configuredAppCard.clickAppToggleBtn();
			assert.equal(configuredAppCard.isAppEnabled, false);
			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.collaborate.app_disabled', { app: this.app.title })
				)
			);

			await configuredAppCard.clickAppToggleBtn();
			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.collaborate.app_enabled', { app: this.app.title })
				)
			);

		});

		test('App Toggle - Should throw 500 something went wrong and toggle value should not be changed', async function (assert) {
			this.app = ZOOM_APP;
			this.server.put(`api/_/${ADMIN_CONFIG_URL}`);
			const dangerFlash = spyFlashMessage('danger');
			await renderComponent();

			assert.equal(configuredAppCard.isAppEnabled, true);

			await configuredAppCard.clickAppToggleBtn();
			assert.equal(configuredAppCard.isAppEnabled, true);

			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong'))
			);
		});

		test('Should use unified msteams authorize link', async function (assert) {
			stubCurrentAccount(testCurrentAccount);
			await renderComponent();

			assert.equal(configuredAppCard.msTeamsAuthorizeLink, this.intl.t('fs.collaborate.upgrade_info', { authorize_link: MS_TEAMS_REAUTH_LINK, learn_more_link: this.app.upgrade.links.learnMore }), 'should use unified config link');
		});

		test('Should use unified msteams config link', async function (assert) {
			stubCurrentAccount(testCurrentAccount);
			await renderComponent();
			assert.equal(configuredAppCard.msTeamsConfigLink, MS_TEAMS_UNIFIED_CONFIG_LINK, 'should use unified config link');
		});

		test('It should show the uninstallation pop-up for zoom', async function (assert) {
			this.app = ZOOM_APP;
			await renderComponent();
			await configuredAppCard.zoomUninstallBtn();
			assert.ok(configuredAppCard.uninstallPopUpBox, 'should show the popup box to uninstall zoom app');
		});

		test('Should render reauthorize link', async function (assert) {
			stubCurrentAccount(testCurrentAccount);
			this.app = ZOOM_APP;
			await renderComponent();
			assert.ok(
				configuredAppCard.reAuthorizeLink.isVisible,
				'reauthorize link visible'
			);
		});
	}
);

import {module, test} from 'qunit';
import {hbs} from 'ember-cli-htmlbars';
import {render} from '@ember/test-helpers';
import {setProperties} from '@ember/object';
import {setupRenderingTest} from 'ember-qunit';
import {setupMirage} from 'ember-cli-mirage/test-support';

import {setupTranslations} from 'freshservice/tests/lib/intl';
import {getSinonContext, setupSinonSandbox} from 'freshservice/tests/lib/sinon-context';
import {stubCurrentAccount} from 'freshservice/tests/lib/stub-current-account';
import {stubCurrentUser} from 'freshservice/tests/lib/stub-current-user';
import TrialNotifierPage from 'freshservice/tests/pages/components/module-dashboard/trial-notifier'

const TEST_ACCOUNT = {
		subscription: {
				account_in_trail: true,
				trial_days: 12,
				default_trail_notifier_days: 20,
		},
		accountData: {sandbox_account: false},
		temp_features: ['ubx'],
}

module('Integration | Component | module-dashboard | trail-notifier', function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
				stubCurrentAccount(TEST_ACCOUNT);

				setProperties(this, {
						store: this.owner.lookup('service:store'),
						router: this.owner.lookup('service:router'),
						sinon: getSinonContext(),
				});
		});

		hooks.afterEach(async function () {
				this.owner.destroy('service:current-user');
				this.owner.destroy('service:current-account');
		});

		test('Should show trial notification banner if trial is active', async function (assert) {
				stubCurrentAccount(TEST_ACCOUNT);
				await render(hbs`<ModuleDashboard::TrialNotifier />`);

				assert.ok(TrialNotifierPage.isVisible, "Trail notifier was visible");
				assert.equal(TrialNotifierPage.trialExpiringMsg,
						this.intl.t('fs.trial.expiring', {no_days: TEST_ACCOUNT.subscription.trial_days}), "Trail notifier expiring message was visible");
				assert.equal(TrialNotifierPage.email, 'sales@freshservice.com', "Trail notifier was email visible");
				assert.equal(TrialNotifierPage.phone, '+1 (866) 832-3090', "Trail notifier phone no was visible");
		});

		test('Should show trial notification banner if trial is expired', async function (assert) {
				stubCurrentAccount({
						...TEST_ACCOUNT,
						subscription: {
								...TEST_ACCOUNT.subscription,
								account_in_trail: false,
								trial_expired: true,
								trial_days: 0,
						},
				});
				await render(hbs`<ModuleDashboard::TrialNotifier />`);

				assert.ok(TrialNotifierPage.isVisible, "Trail notifier was visible");
				assert.equal(TrialNotifierPage.trialExpiredMsg,
						this.intl.t('fs.trial.expired'), "Trail notifier expired message was visible");
		});

		test('Should show trial actions for provided privileges to user', async function (assert) {
				stubCurrentAccount(TEST_ACCOUNT);
				stubCurrentUser({
						privileges: ['manage_account', 'view_admin'],
				})
				await render(hbs`<ModuleDashboard::TrialNotifier />`);

				assert.ok(TrialNotifierPage.isPlanLinkVisible, "Trail notifier choose plan link was visible");
				assert.ok(TrialNotifierPage.isChatBtnVisible, "Trail notifier chat button was visible");
		});

		test('Should open chat widget on talk to us button click', async function (assert) {
				window.fcWidget = {
						open: this.sinon.spy()
				};
				stubCurrentAccount(TEST_ACCOUNT);
				stubCurrentUser({
						privileges: ['manage_account', 'view_admin'],
				})
				await render(hbs`<ModuleDashboard::TrialNotifier />`);

				await TrialNotifierPage.clickChatBtn();
				assert.ok(window.fcWidget.open.calledOnce, "FC Widget open function was called once");
		});

		test('Should prevent choose plan link button trigger if user has not active freshID', async function (assert) {
				stubCurrentAccount(TEST_ACCOUNT);
				stubCurrentUser({
						privileges: ['manage_account', 'view_admin'],
				})
				await render(hbs`<ModuleDashboard::TrialNotifier />`);

				document.querySelector(TrialNotifierPage.planLinkTestId)
						.addEventListener('click', (e) => {
								if (e.defaultPrevented)
										assert.ok(true, "Click event on choose plan link was prevented")
						})

				await TrialNotifierPage.clickPlanLink();
		});

		test('Should prevent choose plan link button trigger if user has no ubx_subscription_id', async function (assert) {
				stubCurrentAccount(TEST_ACCOUNT);
				stubCurrentUser({
						hasActiveFreshId: true,
						privileges: ['manage_account', 'view_admin'],
				})
				await render(hbs`<ModuleDashboard::TrialNotifier />`);

				document.querySelector(TrialNotifierPage.planLinkTestId)
						.addEventListener('click', (e) => {
								if (e.defaultPrevented)
										assert.ok(true, "Click event on choose plan link was prevented")
						});

				await TrialNotifierPage.clickPlanLink();
		});
})

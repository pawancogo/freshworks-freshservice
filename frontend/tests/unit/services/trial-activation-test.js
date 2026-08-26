import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from "freshservice/tests/lib/intl";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { settled } from '@ember/test-helpers';
import { setupWindowMock } from 'ember-window-mock';

const TEST_ACCOUNT_TRAIL_ACTIVE = {
	subscription: {
		subscription_plan: 'Growth',
		trial_subscription_active: null,
		trial_subscription_plan: null
	},
	isThpEnabled: true
};

module('Unit | Service | trial-activation', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupWindowMock(hooks);

	test('Correct Toaster is shown on  trial activation according to plan', async function (assert) {
		const successFlash = spyFlashMessage('success');
		stubCurrentAccount(TEST_ACCOUNT_TRAIL_ACTIVE);
		let service = this.owner.lookup('service:trial-activation');
		assert.ok(service);

		this.server.post('/api/_/trial-subscription', () => {});
		await service.trialToActivate('Pro');
		await settled();
		assert.ok(successFlash.calledWith(this.intl.t('thp_plan.activate.toast_message', { plan: 'Pro' })), 'Trial activation toaster message shown for Pro plan activation');
	});
	test('Error Toaster is shown on failing of trial activation', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		stubCurrentAccount(TEST_ACCOUNT_TRAIL_ACTIVE);
		let service = this.owner.lookup('service:trial-activation');

		this.server.post('/api/_/trial-subscription', {}, 500);
		await service.trialToActivate('Growth');
		await settled();
		assert.ok(errorFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'Error toaster message shown');
	});
});

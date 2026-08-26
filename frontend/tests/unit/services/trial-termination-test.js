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
        trial_subscription_active: 1,
        trial_subscription_plan: 13
    },
    isThpEnabled: true
};

module('Unit | Service | trial-termination', function (hooks) {
    setupTest(hooks);
    setupMirage(hooks);
    setupSinonSandbox(hooks);
    setupTranslations(hooks);
    setupWindowMock(hooks);

    test('Correct Toaster is shown on  trial termination according to plan', async function (assert) {
        const successFlash = spyFlashMessage('success');
        stubCurrentAccount(TEST_ACCOUNT_TRAIL_ACTIVE);
        let service = this.owner.lookup('service:trial-termination');
        assert.ok(service);

        this.server.put('/api/_/trial-subscription/cancel', () => {});
        await service.trialToTerminate('Pro');
        await settled();
        assert.ok(successFlash.calledWith(this.intl.t('thp_plan.terminate.toast_message', { plan: 'Pro' })), 'Trial termination toaster message shown for Pro plan termination');
    });
    test('Error Toaster is shown on failing of trial termination', async function (assert) {
        const errorFlash = spyFlashMessage('danger');
        stubCurrentAccount(TEST_ACCOUNT_TRAIL_ACTIVE);
        let service = this.owner.lookup('service:trial-termination');

        this.server.put('/api/_/trial-subscription/cancel', {}, 500);
        await service.trialToTerminate('Growth');
        await settled();
        assert.ok(errorFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'Error toaster message shown');
    });
});

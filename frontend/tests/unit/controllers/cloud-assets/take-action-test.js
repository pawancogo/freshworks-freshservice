import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

module('Unit | Controller | cloud-assets | take-action', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	let controller, iframeService;

	hooks.beforeEach(function () {
		controller = this.owner.lookup('controller:cloud-assets/take-action');
		iframeService = this.owner.lookup('service:iframe');
		stubCurrentAccount();
	});

	test('should invoke registered callbacks on iframe event', function (assert) {
        const mockEventData = {
			origin: window.location.origin,
			data: {
				channel: 'cloudTakeAction',
				payload: {},
			},
		};
		assert.notOk(controller.toggleTakeActionModal, 'ToggleAssetModal should be false on init');
		mockEventData.data.action = 'open';
		iframeService.onIframeEvent(mockEventData);
		assert.ok(controller.get('toggleTakeActionModal'), 'Take action modal is visible');
        controller.onCloseTakeAction();
		assert.notOk(controller.get('toggleTakeActionModal'), 'Take action modal is closed');
	});
});

import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module('Unit | Controller | request-time-off', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	let controller, sinon;

	hooks.beforeEach(function () {
		sinon = getSinonContext();
		controller = this.owner.lookup('controller:request-time-off/index');
		stubCurrentAccount();
	});

	test('Should show the component when setShowComponent is invoked', function (assert) {
			controller.setShowComponent();
			assert.true(controller.showComponent, "Request time off component is visible");
	});

	test('Show hide the component and trigger the iframe event when closeModel is invoked', function(assert) {
			const postMessageEvent = sinon.spy(window.parent, 'postMessage');
			controller.setShowComponent();
			controller.closeModel();
			assert.false(controller.showComponent, "Request time off component is hidden");
			assert.ok(postMessageEvent.calledOnce, "Iframe event is triggered");
	})
});

import { setupTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { module, test } from 'qunit';

module('Unit | Service | metrics/pir', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	let service;

	hooks.beforeEach(function () {
		this.sinon = getSinonContext();
		service = this.owner.lookup('service:metrics.pir');
	});

	test('trackPirSuggestedResponseAccepted should send metrics', function (assert) {
		assert.expect(1);

		stubCurrentAccount();

		const freddyAddonsService = this.owner.lookup('service:freddy/addon');
		const performSpy = this.sinon.spy(freddyAddonsService.logMetricsApi, 'perform');

		service.trackPirSuggestedResponseAccepted('12345');

		assert.equal(performSpy.callCount, 1, 'Metrics API was called');
	});

});

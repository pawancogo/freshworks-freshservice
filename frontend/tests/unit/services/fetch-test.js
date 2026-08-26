import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Response from 'ember-cli-mirage/response';
import window, { setupWindowMock } from 'ember-window-mock';

module('Unit | Service | Fetch', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupWindowMock(hooks);

	test('it exists', function (assert) {
		let service = this.owner.lookup('service:fetch');
		assert.ok(service);
	});

	test('Window reload is called when fetch api returns day pass not available error', async function (assert) {
		// Testing a random api
		this.server.get('api/_/collaboration/groups', async () => {
			return new Response(403, {}, { code: 'day_pass_not_available' });
		});
		this.sinon = getSinonContext();
		let locationReloadStub = this.sinon.stub(window.location, 'reload');
		let service = this.owner.lookup('service:fetch');
		await service.request('collaboration/groups', {
			method: 'GET',
		});
		// Window is reloaded when api throws `day_pass_not_available` error code
		assert.ok(locationReloadStub.calledOnce);
	});
});

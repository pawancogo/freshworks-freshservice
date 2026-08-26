import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';

module('Unit | Adapter | status maintenance', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.adapter = this.owner.lookup('adapter:status-maintenance');
		this.authAdapter = this.owner.lookup('adapter:auth-response-handler');
	});

	// Replace this with your real tests.
	test('it exists', function (assert) {
		assert.ok(this.adapter);
	});

	test('handleResponse method', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		let sinon = getSinonContext();
		await this.adapter.handleResponse(HTTP_STATUS_CODES.NotFound);
		assert.ok(
			errorFlash.calledOnceWithExactly(this.intl.t('fs.errors.404.resource'))
		);

		// Check for default handleResponse
		this.authAdapter.handleResponse = sinon.spy();
		await this.authAdapter.handleResponse(HTTP_STATUS_CODES.OK);
		assert.ok(this.authAdapter.handleResponse.calledOnce);
	});
});

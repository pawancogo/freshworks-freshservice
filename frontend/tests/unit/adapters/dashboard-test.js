import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { InvalidError } from '@ember-data/adapter/error';
import * as commonUtils from 'freshservice/utils/common';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module('Unit | Adapter | dashboard', function(hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	test('handleResponse returns InvalidError for Forbidden with access_denied', function(assert) {
		const adapter = this.owner.lookup('adapter:dashboard');
		const payload = { code: 'access_denied', message: 'You are not authorized to perform this action.' };
		const result = adapter.handleResponse(HTTP_STATUS_CODES.Forbidden, {}, payload);
		assert.ok(result instanceof InvalidError, 'returns InvalidError');
		assert.strictEqual(result.errors[0].code, 'access_denied');
		assert.strictEqual(result.errors[0].status, String(HTTP_STATUS_CODES.Forbidden));
		assert.deepEqual(result.errors[0].detail, payload);
	});

	test('"whenUnauthorized" opens logout url when payload code is "invalid_credentials"', function(assert) {
		const payload = {
			code: 'invalid_credentials',
		};
		this.sinon = getSinonContext();
		this.openUrlStub = this.sinon.stub(commonUtils, 'openUrl');
		this.adapter = this.owner.lookup('adapter:dashboard');
		this.adapter.whenUnauthorized(payload);
		assert.ok(this.openUrlStub.calledOnceWithExactly('/logout'), 'should open logout url');
	});
});

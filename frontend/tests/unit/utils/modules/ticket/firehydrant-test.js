import { module, test } from 'qunit';
import { isFireHydrantMarketplaceApp } from 'freshservice/utils/modules/ticket/firehydrant';
import { FIREHYDRANT_MARKETPLACE_APP_ID } from 'freshservice/constants/tickets/firehydrant';
import ENV from 'freshservice/config/environment';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module('Unit | Utility | modules/ticket/firehydrant', function () {
	module('isFireHydrantMarketplaceApp', function (hooks) {
		setupSinonSandbox(hooks);

		hooks.beforeEach(function () {
			this.sinon = getSinonContext();
		});

		test('returns false when app is null or undefined', function (assert) {
			assert.false(isFireHydrantMarketplaceApp(null));
			assert.false(isFireHydrantMarketplaceApp(undefined));
		});

		test('non-production: returns true when displayName is FireHydrant', function (assert) {
			this.sinon.stub(ENV, 'buildEnvironment').value('development');
			assert.true(
				isFireHydrantMarketplaceApp({ displayName: 'FireHydrant', id: 999 }),
			);
		});

		test('non-production: returns false when displayName does not match', function (assert) {
			this.sinon.stub(ENV, 'buildEnvironment').value('test');
			assert.false(
				isFireHydrantMarketplaceApp({
					displayName: 'NotFireHydrant',
					id: FIREHYDRANT_MARKETPLACE_APP_ID,
				}),
			);
		});

		test('non-production: returns false when app has no displayName', function (assert) {
			this.sinon.stub(ENV, 'buildEnvironment').value('development');
			assert.false(isFireHydrantMarketplaceApp({ id: FIREHYDRANT_MARKETPLACE_APP_ID }));
		});

		test('production: returns true when numeric id matches FireHydrant marketplace app id', function (assert) {
			this.sinon.stub(ENV, 'buildEnvironment').value('production');
			assert.true(
				isFireHydrantMarketplaceApp({
					id: FIREHYDRANT_MARKETPLACE_APP_ID,
					displayName: 'Other',
				}),
			);
		});

		test('production: returns true when string id matches', function (assert) {
			this.sinon.stub(ENV, 'buildEnvironment').value('production');
			assert.true(
				isFireHydrantMarketplaceApp({ id: String(FIREHYDRANT_MARKETPLACE_APP_ID) }),
			);
		});

		test('production: returns false when id does not match', function (assert) {
			this.sinon.stub(ENV, 'buildEnvironment').value('production');
			assert.false(
				isFireHydrantMarketplaceApp({
					id: FIREHYDRANT_MARKETPLACE_APP_ID + 1,
					displayName: 'FireHydrant',
				}),
			);
		});
	});
});

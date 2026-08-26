import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module('Unit | Service | changes', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		// Stub before first lookup so the changes service gets isD42Enabled: true when injected
		stubCurrentAccount({ isD42Enabled: true });
		this.service = this.owner.lookup('service:changes');
	});

	module('constructD42AssetCollisionURL', function () {
		test('returns hasCIs 0 and empty paramsForCIs when modelSchema has no D42 ids', function (assert) {
			const result = this.service.constructD42AssetCollisionURL({});
			assert.strictEqual(result.hasCIs, 0);
			assert.strictEqual(result.paramsForCIs, '');
		});

		test('returns hasCIs truthy and devices param when modelSchema has deviceIds', function (assert) {
			const result = this.service.constructD42AssetCollisionURL({
				deviceIds: [1, 2],
				assetIds: [],
				resourceIds: [],
				businessappIds: []
			});
			assert.ok(result.hasCIs);
			assert.ok(result.paramsForCIs.includes('devices=1,2'));
		});

		test('returns all param types when modelSchema has multiple D42 id arrays', function (assert) {
			const result = this.service.constructD42AssetCollisionURL({
				deviceIds: [1],
				assetIds: [2],
				resourceIds: [3],
				businessappIds: [4]
			});
			assert.ok(result.hasCIs);
			assert.ok(result.paramsForCIs.includes('devices=1'));
			assert.ok(result.paramsForCIs.includes('assets=2'));
			assert.ok(result.paramsForCIs.includes('resources=3'));
			assert.ok(result.paramsForCIs.includes('business_services=4'));
		});

		test('uses empty array when modelSchema key is missing', function (assert) {
			const result = this.service.constructD42AssetCollisionURL({
				deviceIds: [1]
			});
			assert.ok(result.hasCIs);
			assert.strictEqual(result.paramsForCIs, 'devices=1');
		});
	});

	module('handleAssetCollision with D42 enabled', function (hooks) {
		hooks.beforeEach(function () {
			this.sinon = getSinonContext();
			this.sinon.stub(this.service.moment, 'moment').callsFake((dateStr) => ({
				locale: () => ({ toISOString: () => dateStr || '2024-01-01T10:00:00.000Z' })
			}));
		});

		test('calls constructD42AssetCollisionURL and sets hasAssets from result when isD42Enabled', async function (assert) {
			const fetchStub = this.sinon.stub(this.service.fetch, 'request').resolves({ collision: false });
			this.sinon.stub(this.service.intl, 'formatMessage').callsFake((url, opts) => {
				return `changes/detect-collision?planned_start_date=${opts.plannedStartDate}&planned_end_date=${opts.plannedEndDate}&change_id=${opts.changeId}`;
			});

			const modelSchema = {
				deviceIds: [1, 2],
				status: 1,
				plannedStartDate: '2024-01-01T10:00:00Z',
				plannedEndDate: '2024-01-02T10:00:00Z',
				displayId: 100,
				assets: []
			};

			await this.service.handleAssetCollision(
				modelSchema,
				'change',
				false,
				'changes/detect-collision?planned_start_date={plannedStartDate}&planned_end_date={plannedEndDate}&change_id={changeId}'
			);

			assert.ok(fetchStub.calledOnce, 'fetch called after D42 hasAssets derived from constructD42AssetCollisionURL');
			assert.ok(fetchStub.firstCall.args[0].includes('detect-collision'), 'URL is detect-collision endpoint');
		});

		test('appends paramsForCIs to detectCollisionURL when isNew and isD42Enabled', async function (assert) {
			const fetchStub = this.sinon.stub(this.service.fetch, 'request').resolves({ collision: false });
			this.sinon.stub(this.service.intl, 'formatMessage').callsFake((url, opts) => {
				return `changes/detect-collision?planned_start_date=${opts.plannedStartDate}&planned_end_date=${opts.plannedEndDate}`;
			});

			const modelSchema = {
				deviceIds: [5],
				businessappIds: [10],
				status: 1,
				isNew: true,
				plannedStartDate: '2024-01-01T10:00:00Z',
				plannedEndDate: '2024-01-02T10:00:00Z',
				displayId: 100,
				assets: []
			};

			await this.service.handleAssetCollision(
				modelSchema,
				'change',
				true,
				'changes/detect-collision?planned_start_date={plannedStartDate}&planned_end_date={plannedEndDate}'
			);

			assert.ok(fetchStub.calledOnce);
			const requestedURL = fetchStub.firstCall.args[0];
			assert.ok(requestedURL.includes('devices=5'), 'URL includes devices param');
			assert.ok(requestedURL.includes('business_services=10'), 'URL includes business_services param');
		});
	});
});

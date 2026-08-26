import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { SERVICE_COMPONENTS, configureStatusServicesLinkAttributes, extractIdAfterDelimiter, getActualDisruptionId } from 'freshservice/utils/status-page';
import { COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';
import { STATUS_PAGES_URLS } from 'freshservice/constants/app-components/status-page';
import * as workspaceUtils from 'freshservice/utils/workspace';
import sinon from 'sinon';

const TYPE_SERVICE = COMPONENT_TYPES.SERVICE;
const TYPE_GROUP = COMPONENT_TYPES.GROUP;

/**
 * Build a mock status-service component for testing
 */
function makeService({ id, external_display_id, external_entity_id } = {}) {
	return {
		typeId: TYPE_SERVICE,
		id: String(id || 1),
		settings: {
			external_display_id: external_display_id ?? null,
			external_entity_id: external_entity_id ?? null,
		},
		components: [],
	};
}

/**
 * Build a mock status-group component for testing
 */
function makeGroup(components = []) {
	return {
		typeId: TYPE_GROUP,
		settings: {},
		components,
	};
}

module('Unit | Utility | status-page', function (hooks) {
	setupTest(hooks);

	// ─── SERVICE_COMPONENTS.getStatusServiceIds ───────────────────────────────

	module('SERVICE_COMPONENTS.getStatusServiceIds', function () {
		test('returns empty array when no components', function (assert) {
			assert.deepEqual(
				SERVICE_COMPONENTS.getStatusServiceIds([]),
				[],
				'returns empty array for empty components'
			);
		});

		test('returns legacy external_display_id when useItamIds is false (default)', function (assert) {
			const components = [
				makeService({ id: 1, external_display_id: 10, external_entity_id: 99 }),
				makeService({ id: 2, external_display_id: 20, external_entity_id: 98 }),
			];

			assert.deepEqual(
				SERVICE_COMPONENTS.getStatusServiceIds(components),
				[10, 20],
				'returns external_display_id values in legacy mode'
			);
		});

		test('returns ITAM external_entity_id when useItamIds is true', function (assert) {
			const components = [
				makeService({ id: 1, external_display_id: 10, external_entity_id: 101 }),
				makeService({ id: 2, external_display_id: 20, external_entity_id: 202 }),
			];

			assert.deepEqual(
				SERVICE_COMPONENTS.getStatusServiceIds(components, true),
				[101, 202],
				'returns external_entity_id values in ITAM mode'
			);
		});

		test('skips services where the relevant ID is null or undefined', function (assert) {
			const legacyComponents = [
				makeService({ id: 1, external_display_id: 5 }),
				makeService({ id: 2, external_display_id: null }),
				makeService({ id: 3, external_display_id: 0 }),
			];

			assert.deepEqual(
				SERVICE_COMPONENTS.getStatusServiceIds(legacyComponents),
				[5],
				'skips null/falsy external_display_id in legacy mode'
			);

			const itamComponents = [
				makeService({ id: 1, external_entity_id: 55 }),
				makeService({ id: 2, external_entity_id: null }),
			];

			assert.deepEqual(
				SERVICE_COMPONENTS.getStatusServiceIds(itamComponents, true),
				[55],
				'skips null external_entity_id in ITAM mode'
			);
		});

		test('recurses into nested groups in legacy mode', function (assert) {
			const components = [
				makeGroup([
					makeService({ id: 1, external_display_id: 11 }),
					makeService({ id: 2, external_display_id: 22 }),
				]),
				makeService({ id: 3, external_display_id: 33 }),
			];

			assert.deepEqual(
				SERVICE_COMPONENTS.getStatusServiceIds(components),
				[11, 22, 33],
				'collects IDs from nested groups in legacy mode'
			);
		});

		test('recurses into nested groups in ITAM mode', function (assert) {
			const components = [
				makeGroup([
					makeService({ id: 1, external_entity_id: 111 }),
					makeService({ id: 2, external_entity_id: 222 }),
				]),
				makeService({ id: 3, external_entity_id: 333 }),
			];

			assert.deepEqual(
				SERVICE_COMPONENTS.getStatusServiceIds(components, true),
				[111, 222, 333],
				'collects IDs from nested groups in ITAM mode'
			);
		});
	});

	// ─── SERVICE_COMPONENTS.getSelectedServices ───────────────────────────────

	module('SERVICE_COMPONENTS.getSelectedServices', function () {
		test('returns empty array when no services match', function (assert) {
			const services = [{ id: '99' }, { id: '100' }];
			const components = [makeService({ id: 1, external_display_id: 10 })];

			assert.deepEqual(
				SERVICE_COMPONENTS.getSelectedServices(services, components),
				[],
				'returns empty when no service IDs match'
			);
		});

		test('filters services by legacy external_display_id when useItamIds is false', function (assert) {
			const service10 = { id: '10' };
			const service20 = { id: '20' };
			const service99 = { id: '99' };
			const services = [service10, service20, service99];
			const components = [
				makeService({ id: 1, external_display_id: 10 }),
				makeService({ id: 2, external_display_id: 20 }),
			];

			const result = SERVICE_COMPONENTS.getSelectedServices(services, components);

			assert.equal(result.length, 2, 'returns 2 matching services in legacy mode');
			assert.true(result.includes(service10), 'includes service with id 10');
			assert.true(result.includes(service20), 'includes service with id 20');
		});

		test('filters services by ITAM external_entity_id when useItamIds is true', function (assert) {
			const serviceA = { id: '101' };
			const serviceB = { id: '202' };
			const serviceC = { id: '999' };
			const services = [serviceA, serviceB, serviceC];
			const components = [
				makeService({ id: 1, external_entity_id: 101 }),
				makeService({ id: 2, external_entity_id: 202 }),
			];

			const result = SERVICE_COMPONENTS.getSelectedServices(services, components, true);

			assert.equal(result.length, 2, 'returns 2 matching services in ITAM mode');
			assert.true(result.includes(serviceA), 'includes ITAM service with entity_id 101');
			assert.true(result.includes(serviceB), 'includes ITAM service with entity_id 202');
			assert.false(result.includes(serviceC), 'excludes unmatched service');
		});

		test('works with services inside nested groups', function (assert) {
			const service = { id: '42' };
			const services = [service, { id: '99' }];
			const components = [
				makeGroup([makeService({ id: 1, external_entity_id: 42 })]),
			];

			const result = SERVICE_COMPONENTS.getSelectedServices(services, components, true);

			assert.equal(result.length, 1, 'matches service nested inside a group');
			assert.true(result.includes(service), 'returns the matching service from inside a group');
		});
	});

	module('configureStatusServicesLinkAttributes', function () {
		test('returns link without prefix when workspaceUrlPrefix is empty', function (assert) {
			const sandbox = sinon.createSandbox();
			sandbox.stub(workspaceUtils, 'workspaceUrlPrefix').returns('');

			const result = configureStatusServicesLinkAttributes();
			assert.equal(
				result,
				`target="_blank" rel="noopener noreferrer" href=${STATUS_PAGES_URLS.SERVICE_SETTINGS}`,
				'returns link attributes without prefix when prefix is /'
			);

			sandbox.restore();
		});

		test('returns link with prefix when workspaceUrlPrefix is non-empty', function (assert) {
			const sandbox = sinon.createSandbox();
			sandbox.stub(workspaceUtils, 'workspaceUrlPrefix').returns('ws/1');

			const result = configureStatusServicesLinkAttributes();
			assert.equal(
				result,
				`target="_blank" rel="noopener noreferrer" href=/ws/1${STATUS_PAGES_URLS.SERVICE_SETTINGS}`,
				'returns link attributes with workspace prefix'
			);

			sandbox.restore();
		});
	});

	module('extractIdAfterDelimiter', function () {
		test('returns id as-is when id is null or undefined', function (assert) {
			assert.strictEqual(extractIdAfterDelimiter(null), null, 'returns null for null input');
			assert.strictEqual(extractIdAfterDelimiter(undefined), undefined, 'returns undefined for undefined input');
		});

		test('returns id as-is when id is not a string', function (assert) {
			assert.strictEqual(extractIdAfterDelimiter(123), 123, 'returns number input unchanged');
			assert.strictEqual(extractIdAfterDelimiter(0), 0, 'returns falsy number unchanged');
		});

		test('returns part after delimiter when delimiter is present', function (assert) {
			assert.equal(extractIdAfterDelimiter('prefix:42'), '42', 'extracts value after colon');
			assert.equal(extractIdAfterDelimiter('a-b', '-'), 'b', 'extracts value after custom delimiter');
		});

		test('returns original string when delimiter is not present', function (assert) {
			assert.equal(extractIdAfterDelimiter('no-colon'), 'no-colon', 'returns original string when no colon');
			assert.equal(extractIdAfterDelimiter('abc', '-'), 'abc', 'returns original string when custom delimiter not found');
		});
	});

	module('getActualDisruptionId', function () {
		test('returns id as-is when id is null or undefined', function (assert) {
			assert.strictEqual(getActualDisruptionId(null), null, 'returns null for null input');
			assert.strictEqual(getActualDisruptionId(undefined), undefined, 'returns undefined for undefined input');
		});

		test('returns id as-is when id is not a string', function (assert) {
			assert.strictEqual(getActualDisruptionId(123), 123, 'returns number input unchanged');
			assert.strictEqual(getActualDisruptionId(0), 0, 'returns falsy number unchanged');
		});

		test('returns part after delimiter when delimiter is present', function (assert) {
			assert.equal(getActualDisruptionId('prefix:42'), '42', 'extracts value after colon');
			assert.equal(getActualDisruptionId('a-b'), 'a-b', 'returns original string when custom delimiter not found');
		});
	});
});

import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, find } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import EmberObject from '@ember/object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { SERVICE_HEALTH_STATUS, SERVICE_TYPE_REF_ID } from 'freshservice/constants/services/common';

const TEST_ACCOUNT = {
	features: ['service_awareness']
};

const D42_ACCOUNT = {
	features: ['service_awareness'],
	isD42Enabled: true,
	temp_features: ['itam_powered_from_device42']
};

const SERVICE_ASSET_TYPE_ID = '99';
const HEALTH_KEY = `health_${SERVICE_ASSET_TYPE_ID}`;

function pushServiceAssetType(store) {
	store.push({
		data: {
			id: SERVICE_ASSET_TYPE_ID,
			type: 'asset-type',
			attributes: {
				name: 'Service Type',
				assetTypeRefId: SERVICE_TYPE_REF_ID
			}
		}
	});
}

module('Integration | Component | module-ams/services/health-status', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');
		this.intl = this.owner.lookup('service:intl');
	});

	module('when isD42Enabled is false', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount(TEST_ACCOUNT);
			pushServiceAssetType(this.store);
		});

		test('renders status text for a string health value from typeFields', async function (assert) {
			this.set('row', {
				typeFields: { [HEALTH_KEY]: 'needs_attention' }
			});

			await render(hbs`<ModuleAms::Services::HealthStatus @row={{this.row}} />`);

			const cell = find('[data-test-id="status-cell"]');
			assert.ok(cell, 'status cell is rendered');
			assert.dom(cell).hasText(this.intl.t('fs.services.status.needs_attention'), 'displays translated status text');
			assert.ok(cell.classList.contains('service-status-needs_attention'), 'applies non-D42 CSS class with health key');
			assert.ok(cell.classList.contains('ember-badge'), 'applies ember-badge class when status key is present');
		});

		test('resolves status semantic key via HEALTH_STATUS_ENUM for a numeric health value', async function (assert) {
			this.set('row', {
				typeFields: { [HEALTH_KEY]: 2 }
			});

			await render(hbs`<ModuleAms::Services::HealthStatus @row={{this.row}} />`);

			const cell = find('[data-test-id="status-cell"]');
			assert.ok(cell.classList.contains('service-status-operational'), 'maps numeric enum value 2 to "operational"');
			assert.dom(cell).hasText(this.intl.t('fs.services.status.operational'));
		});

		test('falls back to row direct property when typeFields entry is missing', async function (assert) {
			this.set('row', {
				[HEALTH_KEY]: 'operational',
				typeFields: {}
			});

			await render(hbs`<ModuleAms::Services::HealthStatus @row={{this.row}} />`);

			const cell = find('[data-test-id="status-cell"]');
			assert.ok(cell.classList.contains('service-status-operational'), 'uses row-level property as fallback');
			assert.dom(cell).hasText(this.intl.t('fs.services.status.operational'));
		});

		test('renders dash when health value is unknown', async function (assert) {
			this.set('row', {
				typeFields: { [HEALTH_KEY]: undefined }
			});

			await render(hbs`<ModuleAms::Services::HealthStatus @row={{this.row}} />`);

			const cell = find('[data-test-id="status-cell"]');
			assert.dom(cell).hasText('-', 'displays dash for unknown status');
			assert.ok(cell.classList.contains('ellipsis'), 'applies ellipsis on the cell');
		});

		test('does not render svg icon when D42 is disabled', async function (assert) {
			this.set('row', {
				typeFields: { [HEALTH_KEY]: 'operational' }
			});

			await render(hbs`<ModuleAms::Services::HealthStatus @row={{this.row}} />`);

			assert.dom('[data-test-id="status-cell"] svg').doesNotExist('svg icon is not rendered without D42 temp feature');
		});
	});

	module('when isD42Enabled is true', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount(D42_ACCOUNT);
			pushServiceAssetType(this.store);
		});

		test('resolves D42 constant entry for numeric rank and renders svg icon', async function (assert) {
			this.set('row', EmberObject.create({ health_status: 50 }));

			await render(hbs`<ModuleAms::Services::HealthStatus @row={{this.row}} />`);

			const cell = find('[data-test-id="status-cell"]');
			assert.ok(cell.classList.contains('service-health-status-badge'), 'applies D42 badge layout class');
			assert.dom(cell).includesText(SERVICE_HEALTH_STATUS[50].label, 'displays D42 status label from SERVICE_HEALTH_STATUS');

			const svgEl = find('[data-test-id="status-cell"] svg');
			assert.ok(svgEl, 'svg icon is rendered when D42 is enabled');
		});

		test('SERVICE_HEALTH_STATUS maps each D42 code to the correct name and label', function (assert) {
			assert.expect(12);
			const expectedByCode = {
				50: { name: 'operational', label: 'Operational' },
				150: { name: 'maintenance', label: 'Maintenance' },
				250: { name: 'at_risk', label: 'At Risk' },
				350: { name: 'degraded_performance', label: 'Degraded Performance' },
				450: { name: 'partial_outage', label: 'Partial Outage' },
				600: { name: 'major_outage', label: 'Major Outage' }
			};

			Object.entries(expectedByCode).forEach(([code, { name, label }]) => {
				assert.strictEqual(
					SERVICE_HEALTH_STATUS[code].name,
					name,
					`SERVICE_HEALTH_STATUS[${code}].name is "${name}"`
				);
				assert.strictEqual(
					SERVICE_HEALTH_STATUS[code].label,
					label,
					`SERVICE_HEALTH_STATUS[${code}].label is "${label}"`
				);
			});
		});

		test('renders svg icon for degraded_performance D42 code', async function (assert) {
			this.set('row', EmberObject.create({ health_status: 350 }));

			await render(hbs`<ModuleAms::Services::HealthStatus @row={{this.row}} />`);

			const cell = find('[data-test-id="status-cell"]');
			assert.ok(cell.classList.contains('service-health-status-badge'), 'applies D42 badge layout class');

			const svgEl = find('[data-test-id="status-cell"] svg');
			assert.ok(svgEl, 'svg icon is rendered for degraded_performance');
		});
	});
});

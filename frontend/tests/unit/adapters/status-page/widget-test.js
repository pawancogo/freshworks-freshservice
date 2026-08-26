import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Unit | Adapter | status page/widget', function(hooks) {
  setupTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		const statusPage = { id: 1 };
		const widgetId = 2;
		const statusWidgetsUrl = `/api/_/status/pages/${statusPage.id}/widgets`;
		const statusWidgetsUrlWithId = `/api/_/status/pages/${statusPage.id}/widgets/${widgetId}`;
		const snapshot = {
			adapterOptions: { statusPageId: statusPage.id },
		};
		const modelName = 'status-page/widget';
		const adapter = this.owner.lookup('adapter:status-page/widget');

		setProperties(this, {
			statusPage,
			statusWidgetsUrl,
			statusWidgetsUrlWithId,
			snapshot,
			widgetId,
			modelName,
			adapter
		});
	});

	test('it exists', function (assert) {
		assert.ok(this.adapter, 'Adapter instance exists');
		assert.equal(this.adapter.namespace, 'status', 'namespace works');
	});

	test('_getURI method', function (assert) {
		assert.equal(
			this.adapter._getURI(this.statusPage.id),
			this.statusWidgetsUrl,
			'_getURI method works'
		);
	});

	test('urlForFindAll method', function (assert) {
		assert.equal(
			this.adapter.urlForFindAll(this.modelName, this.snapshot),
			this.statusWidgetsUrl,
			'urlForFindAll method returns correct URL'
		);
	});

	test('urlForCreateRecord method', function (assert) {
		assert.equal(
			this.adapter.urlForCreateRecord(this.modelName, this.snapshot),
			this.statusWidgetsUrl,
			'urlForCreateRecord method returns correct URL'
		);
	});

	test('urlForFindRecord method', function (assert) {
		assert.equal(
			this.adapter.urlForFindRecord(this.widgetId, this.modelName, this.snapshot),
			this.statusWidgetsUrlWithId,
			'urlForFindRecord method returns correct URL'
		);
	});

	test('urlForUpdateRecord method', function (assert) {
		assert.equal(
			this.adapter.urlForUpdateRecord(this.widgetId, this.modelName, this.snapshot),
			this.statusWidgetsUrlWithId,
			'urlForUpdateRecord method returns correct URL'
		);
	});

	test('urlForDeleteRecord method', function (assert) {
		assert.equal(
			this.adapter.urlForDeleteRecord(this.widgetId, this.modelName, this.snapshot),
			this.statusWidgetsUrlWithId,
			'urlForDeleteRecord method returns correct URL'
		);
	});
});

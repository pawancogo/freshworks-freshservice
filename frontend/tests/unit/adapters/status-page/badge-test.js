import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Unit | Adapter | status page/badge', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		const statusPage = { id: 1 };
		const badgeId = 2;
		const statusBadgesUrl = `/api/_/status/pages/${statusPage.id}/badges`;
		const statusBadgesUrlWithId = `/api/_/status/pages/${statusPage.id}/badges/${badgeId}`;
		const snapshot = {
			adapterOptions: { statusPageId: statusPage.id },
		};
		const modelName = 'status-page/badge';
		const adapter = this.owner.lookup('adapter:status-page/badge');

		setProperties(this, {
			statusPage,
			badgeId,
			statusBadgesUrl,
			statusBadgesUrlWithId,
			snapshot,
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
			this.statusBadgesUrl,
			'_getURI method works'
		);
	});

	test('urlForFindAll method', function (assert) {
		assert.equal(
			this.adapter.urlForFindAll(this.modelName, this.snapshot),
			this.statusBadgesUrl,
			'urlForFindAll method returns correct URL'
		);
	});

	test('urlForCreateRecord method', function (assert) {
		assert.equal(
			this.adapter.urlForCreateRecord(this.modelName, this.snapshot),
			this.statusBadgesUrl,
			'urlForCreateRecord method returns correct URL'
		);
	});

	test('urlForFindRecord method', function (assert) {
		assert.equal(
			this.adapter.urlForFindRecord(this.badgeId, this.modelName, this.snapshot),
			this.statusBadgesUrlWithId,
			'urlForFindRecord method returns correct URL'
		);
	});

	test('urlForUpdateRecord method', function (assert) {
		assert.equal(
			this.adapter.urlForUpdateRecord(this.badgeId, this.modelName, this.snapshot),
			this.statusBadgesUrlWithId,
			'urlForUpdateRecord method returns correct URL'
		);
	});

	test('urlForDeleteRecord method', function (assert) {
		assert.equal(
			this.adapter.urlForDeleteRecord(this.badgeId, this.modelName, this.snapshot),
			this.statusBadgesUrlWithId,
			'urlForDeleteRecord method returns correct URL'
		);
	});

});

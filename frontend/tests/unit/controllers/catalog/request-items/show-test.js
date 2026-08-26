import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import CatalogRequestItemShowController from 'freshservice/controllers/catalog/request-items/show';

module('Unit | Controller | catalog/request-items/show', function(hooks) {
	setupTest(hooks);
	setupTranslations(hooks);

	let showController;

	hooks.beforeEach(function() {
		this.owner.register('controller:catalog/request-items/show', CatalogRequestItemShowController);
		showController = this.owner.lookup('controller:catalog/request-items/show');
	});

	hooks.afterEach(function() {
		showController = null;
	});

	test('workspaceIdForMarketplace returns model.workspaceId when model is set', function(assert) {
		showController.model = { workspaceId: 8 };
		assert.strictEqual(showController.workspaceIdForMarketplace, 8,
			'workspaceIdForMarketplace should return model.workspaceId');
	});

	test('workspaceIdForMarketplace returns undefined when model is null', function(assert) {
		showController.model = null;
		assert.strictEqual(showController.workspaceIdForMarketplace, undefined,
			'workspaceIdForMarketplace should be undefined when model is null');
	});
});

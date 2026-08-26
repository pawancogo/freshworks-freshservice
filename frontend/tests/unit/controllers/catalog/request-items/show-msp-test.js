import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import MSPCatalogRequestItemShowController from 'freshservice/msp/controllers/catalog/request-items/show';

module('MSP_ENV: Unit | Controller | catalog/request-items/show', function(hooks) {
	setupTest(hooks);
	setupTranslations(hooks);

	let showController;

	hooks.beforeEach(function() {
		this.owner.register('controller:catalog/request-items/show', MSPCatalogRequestItemShowController);
		showController = this.owner.lookup('controller:catalog/request-items/show');
	});

	hooks.afterEach(function() {
		showController = null;
	});

	test('MSP_ENV: selectedWorkspaceId is null initially', function(assert) {
		assert.strictEqual(showController.selectedWorkspaceId, null,
			'selectedWorkspaceId should be null initially');
	});

	test('MSP_ENV: workspaceIdForMarketplace returns selectedWorkspaceId when set', function(assert) {
		showController.selectedWorkspaceId = 5;
		assert.strictEqual(showController.workspaceIdForMarketplace, 5,
			'workspaceIdForMarketplace should return selectedWorkspaceId when set');
	});

	test('MSP_ENV: setSelectedWorkspaceId action updates selectedWorkspaceId', function(assert) {
		assert.strictEqual(showController.selectedWorkspaceId, null, 'starts as null');

		showController.setSelectedWorkspaceId(4);
		assert.strictEqual(showController.selectedWorkspaceId, 4,
			'selectedWorkspaceId is set to passed value');

		showController.setSelectedWorkspaceId(10);
		assert.strictEqual(showController.selectedWorkspaceId, 10,
			'selectedWorkspaceId can be updated again');
	});
});

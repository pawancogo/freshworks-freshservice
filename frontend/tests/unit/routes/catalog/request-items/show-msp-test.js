import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import MSPCatalogRequestItemsShowRoute from 'freshservice/msp/routes/catalog/request-items/show';

module('MSP_ENV: Unit | Route | catalog/request-items/show', function(hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		this.owner.register('route:catalog/request-items/show', MSPCatalogRequestItemsShowRoute);
		setProperties(this, {
			route: this.owner.lookup('route:catalog/request-items/show'),
			router: this.owner.lookup('service:router'),
			intl: this.owner.lookup('service:intl'),
			sinon: getSinonContext(),
		});
	});

	hooks.afterEach(function() {
		this.owner.destroy('route:catalog/request-items/show');
		this.owner.destroy('service:router');
		this.owner.destroy('service:intl');
	});

	test('MSP_ENV: it exists', function(assert) {
		assert.ok(this.route);
	});

	test('MSP_ENV: should deny access when applicableToWorkspaceIds is empty array', async function(assert) {
		// Arrange
		const modelWithEmptyWorkspaces = {
			applicableToWorkspaceIds: []
		};
		const mockTransition = {
			abort: this.sinon.stub()
		};
		const transitionToSpy = this.sinon.stub(this.router, 'transitionTo');

		// Act
		this.route.afterModel(modelWithEmptyWorkspaces, mockTransition);

		// Assert

		assert.ok(mockTransition.abort.calledOnce, 
			'Transition should be aborted');
		assert.ok(transitionToSpy.calledOnceWith('dashboard.index'), 
			'Should redirect to dashboard');
	});

	test('MSP_ENV: resetController should clear preview, workspace_id and selectedWorkspaceId', async function(assert) {
		// Arrange
		const mockController = {
			set: this.sinon.stub()
		};

		// Act
		this.route.resetController(mockController, true);

		// Assert
		assert.ok(mockController.set.calledThrice, 'Controller set should be called three times');
		assert.ok(mockController.set.calledWith('preview', null), 'Preview should be reset to null');
		assert.ok(mockController.set.calledWith('workspace_id', null), 'Workspace ID should be reset to null');
		assert.ok(mockController.set.calledWith('selectedWorkspaceId', null), 'SelectedWorkspaceId should be reset to null');
	});
});

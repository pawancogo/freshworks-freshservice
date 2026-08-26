import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { USER_VIEW_USAGE_PERCENTAGE } from 'freshservice/constants/sam/sam-constants';

module('Unit | Controller | module-sam | show', function(hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	let sinon, controller;

	hooks.beforeEach(function() {
		sinon = getSinonContext();
		controller = this.owner.lookup('controller:sam/show');
	});

	test('fetchdata sets installations from model.sam', async function(assert) {
		const mockSamModel = {
			getAllInstallations: sinon.stub().resolves({ installations: ['install1', 'install2'] }),
		};
		controller.set('model', { sam: mockSamModel });

		await controller.fetchdata();

		assert.ok(mockSamModel.getAllInstallations.calledOnce, 'getAllInstallations is called');
		assert.deepEqual(controller.installations, ['install1', 'install2'], 'installations are set correctly');
	});

	test('refresh calls refreshCurrentModel action', function(assert) {
		const sendStub = sinon.stub(controller, 'send');

		controller.refresh();

		assert.ok(sendStub.calledWith('refreshCurrentModel'), 'refreshCurrentModel is triggered');
	});

	test('overridedFilterPropOnUsageView returns correct values', function(assert) {
		const filter = [{ operator: '!=', value: '10' }, { operator: '!=', value: '20' }];
		const viewName = 'active';
		USER_VIEW_USAGE_PERCENTAGE[viewName] = { operator: '=', value: '10' };
		assert.ok(controller.overridedFilterPropOnUsageView(filter, viewName), 'Returns true when filter and viewName mismatch usage percentage properties');
	});

	test('routeToUserWithParams transitions with correct queryParams', function(assert) {
		const routerStub = sinon.stub(controller.router, 'transitionTo');

		USER_VIEW_USAGE_PERCENTAGE['active'] = { operator: '=', value: '10' };

		controller.routeToUserWithParams({
			filter: JSON.stringify([{ operator: '!=', value: '10' }]),
			view_name: 'active',
		});

		assert.ok(routerStub.calledOnce, 'transitionTo is called');
		assert.equal(routerStub.args[0][0], 'sam.show.application-user', 'Navigates to correct route');
		assert.deepEqual(
			routerStub.args[0][1].queryParams,
			{
				filter: JSON.stringify([{ operator: '!=', value: '10' }]),
				view_name: 'active',
				view_override: true,
			},
			'queryParams are set correctly'
		);

		controller.routeToUserWithParams({ filter: 'all', view_name: 'active' });
		assert.equal(routerStub.args[1][1].queryParams.view_override, null, 'View override should be null');
	});
});

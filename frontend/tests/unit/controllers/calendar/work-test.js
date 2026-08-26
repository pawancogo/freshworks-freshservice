import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Controller | calendar/work', function(hooks) {
	let originalRouterMethods = {};
  setupTest(hooks);

	hooks.afterEach(function() {
		let routerService = this.owner.lookup('service:router');
		Object.keys(originalRouterMethods).forEach((methodName) => {
			routerService[methodName] = originalRouterMethods[methodName]
		})
		originalRouterMethods = {};
	});

  test('work-calendar controller should exist', function(assert) {
    let controller = this.owner.lookup('controller:calendar/work');
    assert.ok(controller);
  });

	test('updateTransitionState should trasitionTo to route', function(assert) {
    let controller = this.owner.lookup('controller:calendar/work');
		let routerService = this.owner.lookup('service:router');
		originalRouterMethods['transitionTo'] = routerService['transitionTo'];
		routerService['transitionTo'] = function (args) {
			assert.equal(args.user_id, '1');
			assert.equal(args.group_id, '2');
			assert.equal(args.agent_group_tab, 'agent');
			assert.equal(args.entity_type, 'ticket');
		}

    controller.updateTransitionState({
			user_id: '1',
			group_id: '2',
			agent_group_tab: 'agent',
			entity_type: 'ticket'
		})
		assert.ok(controller);
  });
});

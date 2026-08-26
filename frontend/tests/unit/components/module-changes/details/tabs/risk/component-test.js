import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setOwner } from '@ember/application';
import { LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';

module('Unit | Component | module-changes/details/tabs/risk', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		this.ComponentClass = this.owner.factoryFor('component:module-changes/details/tabs/risk').class;
	});

	function createComponentInstance(owner, ComponentClass, args = {}) {
		const instance = Object.create(ComponentClass.prototype);
		setOwner(instance, owner);
		instance.args = args;
		instance.isComponentLoading = true;
		return instance;
	}

	test('eventLifecycleCallback sets isComponentLoading false when action is componentMounted', function (assert) {
		const component = createComponentInstance(this.owner, this.ComponentClass, {
			parentModel: { displayId: 42, workspaceId: 7 },
		});

		assert.true(component.isComponentLoading, 'starts loading');

		component.eventLifecycleCallback({ action: LIFECYCLE_EVENTS.componentMounted });

		assert.false(component.isComponentLoading, 'loader cleared after mount');
	});

	test('eventLifecycleCallback leaves isComponentLoading true for other actions', function (assert) {
		const component = createComponentInstance(this.owner, this.ComponentClass);

		component.eventLifecycleCallback({ action: LIFECYCLE_EVENTS.init });

		assert.true(component.isComponentLoading, 'still loading when action is not componentMounted');
	});

	test('eventLifecycleCallback handles missing message action safely', function (assert) {
		const component = createComponentInstance(this.owner, this.ComponentClass);

		component.eventLifecycleCallback({});

		assert.true(component.isComponentLoading, 'still loading when action is absent');
	});
});

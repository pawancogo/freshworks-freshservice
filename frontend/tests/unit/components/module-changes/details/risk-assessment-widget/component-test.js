import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setOwner } from '@ember/application';

module('Unit | Component | module-changes/details/risk-assessment-widget', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		this.ComponentClass = this.owner.factoryFor(
			'component:module-changes/details/risk-assessment-widget'
		).class;
	});

	function createComponentInstance(owner, ComponentClass, args = {}) {
		const instance = Object.create(ComponentClass.prototype);
		setOwner(instance, owner);
		instance.args = args;
		return instance;
	}

	test('eventLifecycleCallback sets isComponentLoading to false when componentMounted fires', function (assert) {
		const component = createComponentInstance(this.owner, this.ComponentClass);

		component.eventLifecycleCallback({ action: 'componentMounted' });

		assert.false(component.isComponentLoading);
	});
	test('reactWidgetComponentMap returns the changes.risk_assessment_widget config', function (assert) {
		const component = createComponentInstance(this.owner, this.ComponentClass);
		const map = component.reactWidgetComponentMap;

		assert.strictEqual(map.moduleName, 'changes', 'moduleName is changes');
		assert.strictEqual(map.selectorId, 'change-details-risk-assessment', 'selectorId is correct');
		assert.strictEqual(map.componentName, 'ChangeRiskAssessmentWidget', 'componentName is correct');
	});

	test('props returns changeId from model.displayId', function (assert) {
		const component = createComponentInstance(this.owner, this.ComponentClass, {
			model: { displayId: 42 },
		});

		assert.deepEqual(component.props, { changeId: 42 });
	});

	test('messageCallback calls switchTab with the tab from the navigate payload', function (assert) {
		let calledWith = null;
		const component = createComponentInstance(this.owner, this.ComponentClass, {
			switchTab: (tab) => { calledWith = tab; },
		});

		component.messageCallback({ action: 'navigate', payload: { tab: 'risk' } });

		assert.strictEqual(calledWith, 'risk');
	});
});

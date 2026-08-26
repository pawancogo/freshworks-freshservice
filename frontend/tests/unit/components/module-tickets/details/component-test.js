import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setOwner } from '@ember/application';

module('Unit | Component | module-tickets/details', function (hooks) {
	setupTest(hooks);

	function createComponentInstance(owner, { model, childReferences = {} } = {}) {
		const ComponentClass = owner.factoryFor('component:module-tickets/details').class;
		const instance = Object.create(ComponentClass.prototype);
		setOwner(instance, owner);

		instance.args = { model };
		instance.childReferences = childReferences;

		instance.existingAttachmentsBRState = undefined;
		instance.isInitialPageLoadBRExecuted = false;
		instance.refreshAttachmentListAfterBRExecute = false;
		instance.existingAttachmentsId = [];
		instance.attachmentListState = {};

		return instance;
	}

	test('afterBRExecute calls quickActions.setAgentFieldState when reference is present', function (assert) {
		assert.expect(1);

		const setAgentFieldState = () => assert.ok(true, 'setAgentFieldState invoked');

		const model = {
			brFieldStates: { attachment_ids: { hidden: false } },
		};

		const instance = createComponentInstance(this.owner, {
			model,
			childReferences: { quickActions: { setAgentFieldState } },
		});

		instance.afterBRExecute();
	});
});


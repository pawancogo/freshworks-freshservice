import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { render, settled } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { module, test } from 'qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupRenderingTest } from 'ember-qunit';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ManageAssignmentSlider from 'freshservice/tests/pages/components/module-workloads/sliders';

module('Integration | Component | module-workloads/manage-assignment-slider/edit-assignment', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function(){
		set(this, 'store', this.owner.lookup('service:store'));
		this.store.pushPayload({
			agents: [{ id: 41, time_zone: 'Chennai', timeZone: 'Chennai' }]
		});
		this.store.pushPayload({
			changes: [{ id: 8, humanDisplayId: "CHN-8", agentId: 41, groupId: 81, time_zone: 'Chennai', timeZone: 'Chennai' }]
		});
	})

	async function renderComponent() {
		this.set('closeSlider', () => { });
		this.set('updateModelSchema', () => { });
		this.set('assignmentToBeEdited', {
			entityName: 'change',
			humanDisplayId: "CHN-8",
			id: 8,
			displayId: 8,
			isEditable: true
		});

		await render(hbs`
	    <UiComponents::UiModal @toggleModal={{true}} @defaultModal={{false}}
	      @modalClassBindings="manage-assignment-slider"
	      @closeOnOutsideClick={{false}} @sideModalDirection="right" @closeAction={{this.closeSlider}} as |modal|>
	     <ModuleWorkloads::ManageAssignmentSlider::EditAssignment @updateModelSchema={{this.updateModelSchema}} @refreshMatrixData={{this.closeSlider}} @modalSlider={{modal}} @showBackLink={{true}} @assignment={{
	        this.assignmentToBeEdited }} @cancelEditAssignment={{this.closeSlider}} />
	    </UiComponents::UiModal>`);
	}

	test('it renders edit form', async function (assert) {
		await renderComponent.call(this);

		let editFormTitle = this.element.querySelector('.wlm-edit-assignments-title');
		assert.ok(editFormTitle,'Test for Gannt udpate','Title rendered');
	});

	test('it applies business rules', async function (assert) {
		stubCurrentAccount({ features: ['business_rules'] });
		this.moduleFields = this.owner.lookup('service:module-fields');
		await this.moduleFields.fetchModuleFields.perform('change');

		await renderComponent.call(this);

		assert.notOk(ManageAssignmentSlider.editForm.priority.isPresent, 'Priority field is hidden initially');

		// Trigger BR execution by changing status
		await ManageAssignmentSlider.editForm.status.openDropdown();
		await ManageAssignmentSlider.editForm.status.selectOption();
		await settled();

		assert.ok(ManageAssignmentSlider.editForm.priority.isPresent, 'Priority field is visible after status change');
	});
});

import { module, test } from 'qunit';
import { set } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { fillIn, render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

module('Integration | Component | module-workloads/manage-assignment-slider/edit-assignment/change-form', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(function () {
		set(this, 'store', this.owner.lookup('service:store'));
		this.store.pushPayload({ 'change_form_fields': [{ id: '120', name: 'description', label: 'Description',choices:[] }] });
	});

	test('it renders change form', async function (assert) {
		this.set('assignment', { entityName: 'change' });
		this.set('modelSchema', {
			agentId: '41',
			humanDisplayId: 'CHN-8',
			displayId: 8,
			description: "change form",
			id: 8,
			get: () => {}
		});

		this.set('onUpdate', () => {});
		this.set('isDisabled', () => { return false });
		this.set('applyBusinessRules', () => { });
		this.set('brFormFields', []);
		this.set('agentOptions', []);

		await render(hbs`
      <ModuleWorkloads::ManageAssignmentSlider::EditAssignment::ChangeForm 
      	@assignment={{this.assignment}}
        @onUpdate={{this.onUpdate}} 
        @agentKey="agentId" 
        @modelSchema={{this.modelSchema}} 
        @isDisabled={{this.isDisabled}}
        @brFormFields={{this.brFormFields}} 
        @agentOptions={{this.agentOptions}}
        @applyBusinessRules={{this.applyBusinessRules}}>
      </ModuleWorkloads::ManageAssignmentSlider::EditAssignment::ChangeForm>
    `);

		let editForDisplayId = this.element.querySelector('[data-test-id="wlm-edit-heading"]');
		let entityUrl = (editForDisplayId.href).includes('itil/changes/8');

		assert.equal(editForDisplayId.innerText, '#CHN-8', 'Display Id matches');
		assert.ok(entityUrl, 'Entity link matches');

		await waitFor('.fr-element.fr-view', { timeout: 1000 });
		await fillIn('.fr-element.fr-view', 'updated description');

		assert.equal(this.element.querySelector('.fr-element.fr-view').innerText, 'updated description', 'Description updated');
	});
});

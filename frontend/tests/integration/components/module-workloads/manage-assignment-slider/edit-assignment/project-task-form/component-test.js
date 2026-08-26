import { hbs } from 'ember-cli-htmlbars';
import { render, waitFor, fillIn } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

module('Integration | Component | module-workloads/manage-assignment-slider/edit-assignment/project-task-form', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);

	test('it renders project task form', async function (assert) {
		// Set any properties with this.set('myProperty', 'value');
		// Handle any actions with this.set('myAction', function(val) { ... });
		this.set('assignment', { entityName: 'project_task' });
		this.set('modelSchema', {
			agentId: '41',
			ownerId: '41',
			humanDisplayId: 'PRJ-8',
			key: 'PRJ-8',
			id: 8,
			get:()=>{},
			description: "Project task form",
			project: {
				get: () => {
					return 'PRJ'
				}
			}
		});
		this.set('onUpdate', () => {
		});
		this.set('isDisabled', () => { });
		this.set('applyBusinessRules', () => { });
		this.set('brFormFields', []);
		this.set('agentOptions', []);

		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::EditAssignment::ProjectTaskForm @assignment={{this.assignment}} @onUpdate={{this.onUpdate}}
  @agentKey="agentId" @modelSchema={{this.modelSchema}} @isDisabled={{this.isDisabled}}
  @brFormFields={{this.brFormFields}} @agentOptions={{this.agentOptions}}
  @applyBusinessRules={{this.applyBusinessRules}} />`);
		let projectDisplayId = this.element.querySelector('[data-test-id="goto-project-task-page"]');
		assert.equal(projectDisplayId.innerText, '#PRJ-8', 'Display Id matches');
		await waitFor('.fr-element.fr-view', { timeout: 1000 });
		await fillIn('.fr-element.fr-view', 'updated description');
		assert.equal(this.element.querySelector('.fr-element.fr-view').innerText, 'updated description', 'Description updated');
	});
});

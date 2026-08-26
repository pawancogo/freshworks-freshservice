import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import hbs from 'htmlbars-inline-precompile';
import sams from 'freshservice/mirage/fixtures/sams';
import users from 'freshservice/mirage/fixtures/users';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import samList from 'freshservice/tests/pages/components/module-sam/sam-list';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import moduleSamData from 'freshservice/mirage/constants/module-sam';

// Freshservice details from sams fixture is used here
const FRESHSERVICE = sams.find((app) => app.id === 2);

const AARON_USER_REF = users.find((inst) => inst.id === 1);

module('Integration | Component | module-sam | light-table-components | managed-by-edit', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		stubCurrentUser(moduleSamData.MANAGE_CI_STUB_USER);
		let store = this.owner.lookup('service:store');
		let model = store.createRecord('sam', FRESHSERVICE);

		let row = {
			content : model
		}

		this.set('row', row);
	});

	test('it should render the managed by user name when value is passed', async function(assert) {

		await render(hbs`<ModuleSam::LightTableComponents::ManagedByEdit
			@row={{this.row}}
		/>`);

		let userName = await samList.formUtils.getDataForField('managedBy', true);
		assert.equal(userName.selected, FRESHSERVICE.managedBy.name);
	});

	test('setting a different managed by user should reflect properly in the component', async function(assert) {
		this.server.create('user', AARON_USER_REF);

		await render(hbs`<ModuleSam::LightTableComponents::ManagedByEdit
			@row={{this.row}}
		/>`);

		await samList.formUtils.autocompleteSelectMultiple('managedBy', AARON_USER_REF.name, 0);

		let userName = await samList.formUtils.getDataForField('managedBy', true);
		assert.equal(userName.selected, AARON_USER_REF.name);
	});

	test('it should show error toastr message and rollback in error scenario', async function(assert) {
		this.server.create('user', AARON_USER_REF);

		let errorFlashSpy = spyFlashMessage('danger');

		// This is done to make sure that ember does not consider the model as new
		this.row.content.save();

		// Mocking the api to throw error
		this.server.put('/applications/:id', () => {

			return {
				errors: [{}]
			};

		}, 500);

		await render(hbs`<ModuleSam::LightTableComponents::ManagedByEdit
			@row={{this.row}}
		/>`);

		await samList.formUtils.autocompleteSelectMultiple('managedBy', AARON_USER_REF.name, 1);

		let userName = await samList.formUtils.getDataForField('managedBy', true);

		assert.ok(await errorFlashSpy.calledOnce);
		assert.equal(userName.selected, FRESHSERVICE.managedBy.name);
	});

	test('it should`t editable if current user does not have mange_ci privilege', async function(assert) {
		this.server.create('user', AARON_USER_REF);
		stubCurrentUser(moduleSamData.VIEW_CI_STUB_USER);

		await render(hbs`<ModuleSam::LightTableComponents::ManagedByEdit
		@row={{this.row}}
		/>`);
		assert.dom('[data-test-id="managed-by"]').hasClass('no-link');
	});

	test('it should editable if current user has mange_ci privilege', async function(assert) {
		this.server.create('user', AARON_USER_REF);
		stubCurrentUser(moduleSamData.MANAGE_CI_STUB_USER);

		await render(hbs`<ModuleSam::LightTableComponents::ManagedByEdit
			@row={{this.row}}
		/>`);
		assert.dom('[data-test-id="managed-by"]').doesNotHaveClass('no-link');
	});

});

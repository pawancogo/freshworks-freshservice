import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import hbs from 'htmlbars-inline-precompile';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import sinon from 'sinon';

import form from 'freshservice/tests/pages/components/module-sam/form';
import sams from 'freshservice/mirage/fixtures/sams';
import moduleSamData from 'freshservice/mirage/constants/module-sam';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";

const CATEGORYNAME = 'accounts';
const CATEGORYNAMENEW = 'accounts new';
const FRESHSERVICE = 'Freshservice';
const FRESHWORKS = 'Freshworks';
const CATEGORY_IT = 'IT Service Management';

module('Integration | Component | module-sam | form', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		this.store = this.owner.lookup('service:store');

		this.server.loadFixtures('applicationFields');
		this.store = this.owner.lookup('service:store');
		this.store.pushPayload(workspaceListData);
		this.sinon = getSinonContext();

		// storing data in store as we are peeking this value from component
		await this.store.findAll('application-field');

		this.set('toggleModal', true);
		this.set('updateModal', sinon.spy());
	});

	/* Create scenarios */

	test('status field should select managed by default', async function(assert) {

		// Act
		await render(hbs`<ModuleSam::Form class="flt-right app-add" @toggleModal={{this.toggleModal}} @updateModal={{this.updateModal}}/>`);
		await form.triggerAdd();

		// Assert
		let fieldDetails = await form.formUtils.getDataForField('status', true);
		
		assert.ok(this.updateModal.calledOnce, 'Update modal method is called on trigger');

		// assert.equal(fieldDetails.selected, this.intl.t('fs.applications.list.status_map.managed'));
		assert.ok(fieldDetails.selected.includes('fs.applications.list.status_map.managed'));

	});

	test('software type should have three options and status field should have six options', async function(assert) {
		// Act
		await render(hbs`<ModuleSam::Form class="flt-right app-add" @toggleModal={{this.toggleModal}} @updateModal={{this.updateModal}}/>`);
		await form.triggerAdd();

		// Assert
		let status = await form.formUtils.getDataForField('status', true);
		let type = await form.formUtils.getDataForField('applicationType', true);

		assert.equal(status.options.length, 6);
		assert.equal(type.options.length, 3);

	});

	test('category field should return searched category if present', async function(assert) {
		// Arrange
		this.server.loadFixtures('applicationCategories');

		// Act
		await render(hbs`<ModuleSam::Form class="flt-right app-add" @toggleModal={{this.toggleModal}} @updateModal={{this.updateModal}}/>`);
		await form.triggerAdd();
		await form.formUtils.autocompleteSelectMultiple('category', CATEGORYNAME, 1);

		// Assert
		let category = await form.formUtils.getDataForField('category', true);

		assert.equal(category.selected.trim(), CATEGORYNAME);

	});

	test('category field should provide option to add category if not already present', async function(assert) {
		// Arrange
		this.server.loadFixtures('applicationCategories');

		// Act
		await render(hbs`<ModuleSam::Form class="flt-right app-add" @toggleModal={{this.toggleModal}} @updateModal={{this.updateModal}}/>`);
		await form.triggerAdd();
		await form.formUtils.autocompleteSelectMultiple('category', CATEGORYNAMENEW, 1);

		// Assert
		let category = await form.formUtils.getDataForField('category', true);

		assert.equal(category.selected.trim(), CATEGORYNAMENEW);

		// Act
		await form.closeModal();

		// Assert
		assert.notOk(form.exists);
	});

	test('the submit and trigger button label to display properly in add/edit scenario', async function(assert) {
		// Arrange
		// Freshservice details from sams fixture is used here
		let model = sams.find((app) => app.id === 2);

		let storeRecord = this.store.createRecord('sam', model);

		this.set('model', storeRecord);
		this.set('refresh', () => {});

		// Act - new
		await render(hbs`<ModuleSam::Form class="flt-right app-add" @toggleModal={{this.toggleModal}} @updateModal={{this.updateModal}}/>`);

		let addTriggerLabel = form.addSamTriggerText;

		await form.triggerAdd();

		let addSubmitLabel = form.formSubmitText;

		// Act - edit
		await render(hbs`<ModuleSam::Form class="flt-right"
                @isEdit	    = {{true}}
                @model	    = {{this.model}}
                @refresh    = {{this.refresh}}
                @toggleModal={{this.toggleModal}}
                @updateModal={{this.updateModal}}
            />`);

		let editTriggerLabel = form.editSamTriggerText;

		await form.triggerEdit();

		let editSubmitLabel = form.formSubmitText;

		// Assert
		assert.equal(addTriggerLabel, this.intl.t('fs.applications.add.new_software'));
		assert.equal(addSubmitLabel, this.intl.t('fs.form.button.save'));
		assert.equal(editTriggerLabel, this.intl.t('fs.common.edit'));
		assert.equal(editSubmitLabel, this.intl.t('fs.form.button.save'));

	});

	/* edit scenarios */

	test('it should show the description field on edit if description is present', async function(assert) {
		// Arrange
		this.set('refresh', () => {});

		// Freshservice details from sams fixture is used here
		let model = sams.find((app) => app.id === 2);

		let storeRecord = this.store.createRecord('sam', model);

		this.set('model', storeRecord);

		// Act
		await render(hbs`<ModuleSam::Form class="flt-right"
			@isEdit	    = {{true}}
			@model	    = {{this.model}}
			@refresh    = {{this.refresh}}
			@toggleModal={{this.toggleModal}} @updateModal={{this.updateModal}}
		/>`);


		await form.triggerEdit();

		// Assert
		assert.ok(form.descriptionExists);

	});

	test('it should display the saved fields properly in the model', async function(assert) {
		// Arrange

		let router = this.owner.lookup("router:main");
		// Freshservice details from sams fixture is used here
		let model = sams.find((app) => app.id === 2);

		let storeRecord = this.store.createRecord('sam', model);

		this.set('model', storeRecord);
		this.set('refresh', () => {});

		router.setupRouter();

		// Act
		await render(hbs`<ModuleSam::Form class="flt-right"
			@isEdit	    = {{true}}
			@model	    = {{this.model}}
			@refresh    = {{this.refresh}}
			@toggleModal={{this.toggleModal}}
			@updateModal={{this.updateModal}}
		/>`);

		await form.triggerEdit();

		// Assert
		let status = await form.formUtils.getDataForField('status', true);
		let type = await form.formUtils.getDataForField('applicationType', true);
		let category = await form.formUtils.getDataForField('category', true);
		let publisher = await form.formUtils.getDataForField('manufacturer', true);
		let managedBy = await form.formUtils.getDataForField('managedBy', true);

		assert.equal(form.nameValue, model.name);
		assert.equal(form.descriptionValue, model.description);
		assert.equal(form.notesValue, model.notes);
		// assert.equal(type.selected, this.intl.t('fs.common.saas'));
		// assert.equal(status.selected, this.intl.t('fs.applications.list.status_map.managed'));

		assert.ok(type.selected.includes('fs.common.saas'));
		assert.ok(status.selected.includes('fs.applications.list.status_map.managed'));
		assert.equal(category.selected.trim(), model.category);
		assert.equal(publisher.selected.trim(), model.manufacturer.name);
		assert.equal(managedBy.selected.trim(), model.managedBy.name);

	});

	test('it should show toaster error and model should not close when the software name already exists in db', async function(assert) {
		stubCurrentUser({
			userData: {
				privileged_workspaces: {
					manage_ci: [8]
				}
			}
		});
		stubCurrentAccount(moduleSamData.ESM_FLAG_SINGLE_WORKSPACE);
		// Arrange
		let errorFlashSpy = spyFlashMessage('danger');

		// Freshservice details from sams fixture is used here
		let model = this.store.createRecord('sam', sams.find((app) => app.id === 2));
		model.workspaceId = 8;
		this.set('refresh', () => {});

		// mocking application save and throwing error
		this.server.post('api/_/applications', () => {

			return {
				errors: [{
						code: 'duplicate_value',
						field: 'name',
						message: 'It should be a unique value'
				}]
			};

		}, 403);

		this.set('model', model);

		// Act
		await render(hbs`<ModuleSam::Form class="flt-right"
			@isEdit	    = {{true}}
			@model	    = {{this.model}}
			@refresh    = {{this.refresh}}
			@toggleModal={{this.toggleModal}}
			@updateModal={{this.updateModal}}
		/>`);


		await form.triggerEdit();
		await form.submitForm();

		assert.ok(form.exists);
		assert.ok(await errorFlashSpy.calledOnce);

	});

	test('it should show toaster error and model should not close when the saas software status is ignore and allowStatusChange is false', async function(assert) {
		// Arrange
		let errorFlashSpy = spyFlashMessage('danger');

		// Freshservice details from sams fixture is used here
		const samServerData = this.server.create('sam', {
			status : 'ignored'
		});

		const model = await this.store.findRecord('sam', samServerData.id);
		model.set('status','manged');
		model.set('allowStatusChange',false);
		model.set('applicationType','saas');

		this.set('refresh', () => {});
		this.set('model', model);

		// Act
		await render(hbs`<ModuleSam::Form class="flt-right"
			@isEdit	    = {{true}}
			@model	    = {{this.model}}
			@refresh    = {{this.refresh}}
			@toggleModal={{this.toggleModal}}
			@updateModal={{this.updateModal}}
		/>`);


		await form.triggerEdit();
		await form.submitForm();

		assert.ok(form.exists);
		assert.ok(await errorFlashSpy.calledOnce);

	});

	test('it should show toaster error and model should not close when the saas software status is ignore and allowStatusChange is false in backend', async function(assert) {
		stubCurrentUser({
			userData: {
				privileged_workspaces: {
					manage_ci: [8]
				}
			}
		});
		// Arrange
		let errorFlashSpy = spyFlashMessage('danger');

		// Freshservice details from sams fixture is used here
		let model = this.store.createRecord('sam', sams.find((app) => app.id === 2));
		model.workspaceId = 8;

		this.set('refresh', () => {});

		// mocking application save and throwing error
		this.server.post('api/_/applications', () => {

			return {
				errors: [{
					detail: {
						code: 'application_ignore_status_change_restricted',
						message: 'The status change for this ignored software is restricted due to detected duplicates.'
					}
				}]
			};

		}, 403);

		this.set('model', model);

		// Act
		await render(hbs`<ModuleSam::Form class="flt-right"
			@isEdit	    = {{true}}
			@model	    = {{this.model}}
			@refresh    = {{this.refresh}}
			@toggleModal={{this.toggleModal}}
			@updateModal={{this.updateModal}}
		/>`);


		await form.triggerEdit();
		await form.submitForm();

		assert.ok(form.exists);
		assert.ok(await errorFlashSpy.calledOnce);

	});



	/* Product directory scenarios */

	test('it should autopopulate values in the field when product directory is integrated', async function(assert) {
		// Arrange
		let model = this.store.createRecord('sam', {});

		this.set('model', model);
		this.set('refresh', () => {});

		// Act
		await render(hbs`<ModuleSam::Form class="flt-right"
            @model							= {{this.model}}
            @refresh						= {{this.refresh}}
            @productDirectoryIntegration	= {{true}}
            @toggleModal={{this.toggleModal}}
            @updateModal={{this.updateModal}}
        />`);

		await form.triggerAdd();
		await form.formUtils.autocompleteSelectMultiple('name', FRESHSERVICE, 1);

		// Assert
		let name = await form.getName();
		let status = await form.formUtils.getDataForField('status', true);
		let type = await form.formUtils.getDataForField('applicationType', true);
		let category = await form.formUtils.getDataForField('category', true);
		let publisher = await form.formUtils.getDataForField('manufacturer', true);

		assert.equal(name, FRESHSERVICE);

		// Translations are happening in the format t:fs.common.saas() for below string, hence hard coded
		// assert.equal(type.selected, this.intl.t('fs.common.saas'));
		// assert.equal(status.selected, this.intl.t('fs.applications.list.status_map.managed'));

		assert.ok(type.selected.includes('fs.common.saas'));
		assert.ok(status.selected.includes('fs.applications.list.status_map.managed'));
		assert.equal(category.selected.trim(), CATEGORY_IT);
		assert.equal(publisher.selected.trim(), FRESHWORKS);

	});

	test('software name options to be highlighted on hover', async function(assert) {
		// Arrange
		let model = this.store.createRecord('sam', {});

		this.set('model', model);
		this.set('refresh', () => {});

		// Act
		await render(hbs`<ModuleSam::Form class="flt-right"
			@model							= {{this.model}}
			@refresh						= {{this.refresh}}
			@productDirectoryIntegration	= {{true}}
			@toggleModal={{this.toggleModal}}
			@updateModal={{this.updateModal}}
		/>`);

		await form.triggerAdd()
			.openSoftwareSelect()
			.fillSoftwareSearch(FRESHSERVICE)
			.mouseOverOption();

		// Assert
		assert.ok(form.isOptionHighlighted);

	});

	test('software form doesn`t have workspace visible in single ws mode', async function(assert) {
		let model = this.store.createRecord('sam', {});
		stubCurrentUser(moduleSamData.PRIVILEGED_WORKSPACE_STUB_USER);
		stubCurrentAccount(moduleSamData.ESM_FLAG_SINGLE_WORKSPACE);
		this.set('model', model);
		this.set('refresh', () => {});

		await render(hbs`<ModuleSam::Form class="flt-right"
			@model							= {{this.model}}
			@refresh						= {{this.refresh}}
			@productDirectoryIntegration	= {{true}}
			@toggleModal={{this.toggleModal}}
			@updateModal={{this.updateModal}}
		/>`);

		await click('[data-test-id="add-software"]');
		assert.dom('[data-test-field-name="workspaceId"]').isNotVisible();
	});

	test('software form doesn`t have workspace in single workspace account', async function(assert) {
		let model = this.store.createRecord('sam', {});
		stubCurrentUser(moduleSamData.PRIVILEGED_WORKSPACE_STUB_USER);
		stubCurrentAccount(moduleSamData.ESM_FLAG_SINGLE_WORKSPACE);
		this.set('model', model);
		this.set('refresh', () => {});

		await render(hbs`<ModuleSam::Form class="flt-right"
			@model							= {{this.model}}
			@refresh						= {{this.refresh}}
			@productDirectoryIntegration	= {{true}}
			@toggleModal={{this.toggleModal}}
			@updateModal={{this.updateModal}}
		/>`);

		await click('[data-test-id="add-software"]');
		assert.dom('[data-test-field-name="workspaceId"]').hasAttribute('hidden');
	});

	test('software form has workspace dropdown', async function(assert) {
		let model = this.store.createRecord('sam', {});
		stubCurrentUser(moduleSamData.PRIVILEGED_WORKSPACE_STUB_USER);
		stubCurrentAccount(moduleSamData.ESM_FLAG_MULTI_WORKSPACE);
		this.set('model', model);
		this.set('refresh', () => {});

		await render(hbs`<ModuleSam::Form class="flt-right"
			@model							= {{this.model}}
			@refresh						= {{this.refresh}}
			@productDirectoryIntegration	= {{true}}
			@toggleModal={{this.toggleModal}}
			@updateModal={{this.updateModal}}
		/>`);

		await click('[data-test-id="add-software"]');
		assert.dom('[data-test-field-name="workspaceId"]').exists();
	});

});

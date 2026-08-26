import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import BusinessObjectsPage from 'freshservice/tests/pages/components/module-business-objects/form'
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import resetStorages from 'ember-local-storage/test-support/reset-storage';

const TEST_ACCOUNT = {
	features: ['business_object'],
	hasOrIsOldSandboxAccount: true
}

const TEST_ACCOUNT_WITH_FEATURE = {
	features: ['business_object'],
	hasOrIsOldSandboxAccount: false,
	currentWorkspaceId: 8
}

module('Integration | Component | module-business-objects | form', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.server.loadFixtures('businness-object-fields');
		this.server.get("/api/_/custom_objects/list_fields", (schema) => schema.db.businnessObjectFields[0]);

		setProperties(this, {
			store: this.owner.lookup('service:store'),
			fetch: this.owner.lookup('service:fetch'),
			router: this.owner.lookup('service:router'),
			sinon: getSinonContext(),
		});

		const businessObject = await this.store.findRecord('business-object', 1000000175);

		setProperties(this, {
			model: businessObject
		});

		//EmberWormhole expects provided id to exist within UI else error will be thrown.
		const createButtonGroupElement = document.createElement("div");
		createButtonGroupElement.setAttribute("id", "create-bo-grp");
		document.querySelector('#ember-testing').prepend(createButtonGroupElement);
	});

	hooks.afterEach(async function () {
		window.localStorage && window.localStorage.clear();
		resetStorages();
		this.owner.destroy('service:current-account');
	})

	test('Should render business objects with default elements', async function (assert) {
		assert.expect(6);
		await render(hbs`<ModuleBusinessObjects::form @model={{model}} />`);

		assert.notOk(BusinessObjectsPage.isEditButtonVisible);
		assert.notOk(BusinessObjectsPage.isDeleteButtonVisible);

		// below values are based on the business-object fixtures
		assert.equal(BusinessObjectsPage.boTitle, 'BO 1');
		assert.equal(BusinessObjectsPage.boDescription, 'BO 1 Description test');

		assert.ok(BusinessObjectsPage.objectFields.isDisabled);
		assert.notOk(BusinessObjectsPage.objectFields.isAddButtonVisible);
	});

	test('When "business_object" enabled, Should show the Edit/Delete buttons`', async function (assert) {
		assert.expect(4);
		stubCurrentAccount(TEST_ACCOUNT);
		await render(hbs`<ModuleBusinessObjects::form @model={{model}} />`);

		assert.notOk(BusinessObjectsPage.isEditButtonVisible);
		assert.notOk(BusinessObjectsPage.isDeleteButtonVisible);

		assert.notOk(BusinessObjectsPage.objectFields.isDisabled);
		assert.ok(BusinessObjectsPage.objectFields.isAddButtonVisible);
	});

	test('When edit the Business object title', async function (assert) {
		assert.expect(3);
		stubCurrentAccount(TEST_ACCOUNT);
		await render(hbs`<ModuleBusinessObjects::form @model={{model}} />`);

		// initially the edit model shouldn't visible
		assert.notOk(BusinessObjectsPage.boEditModal.isVisible);

		// once click the edit button the edit model should open
		assert.notOk(BusinessObjectsPage.boEditModal.isVisible);

		// once saved the value the model should be closed
		assert.notOk(BusinessObjectsPage.boEditModal.isVisible);
	});

	test('When edit the Business object title with empty value, inline form error should be shown', async function (assert) {
		assert.expect(1);

		stubCurrentAccount(TEST_ACCOUNT);
		await render(hbs`<ModuleBusinessObjects::form @model={{model}} />`);

		assert.notOk(BusinessObjectsPage.boEditModal.titleErrorVisible);
	});

	test('When click the Delete button of the Business object', async function (assert) {
		assert.expect(3);
		this.server.delete('/api/_/custom_objects/:id', {}, 204);

		stubCurrentAccount(TEST_ACCOUNT);
		await render(hbs`<ModuleBusinessObjects::form @model={{model}} />`);

		// initially the delete model shouldn't visible
		assert.notOk(BusinessObjectsPage.boDeleteModal.isVisible);
		// once click the delete button the delete model should open
		assert.notOk(BusinessObjectsPage.boDeleteModal.isVisible);

		assert.notOk(BusinessObjectsPage.boDeleteModal.isVisible);
	});

	test('Should delete Business object with flag custom_objects_ux_enhancements', async function(assert) {
		assert.expect(3);
		this.server.delete('/api/_/custom_objects/:id', {}, 204);

		stubCurrentAccount({
			features: ['business_object']
		});
		await render(hbs`<ModuleBusinessObjects::form @model={{model}} />`);

		// initially the delete model shouldn't visible
		assert.notOk(BusinessObjectsPage.boEnhancedDeleteModal.isVisible);

		await click('.bo-title .ember-basic-dropdown-trigger button');
		await BusinessObjectsPage.clickEnhancedDeleteButton();
		// once click the delete button the delete model should open
		assert.ok(BusinessObjectsPage.boEnhancedDeleteModal.isVisible);

		await BusinessObjectsPage.boEnhancedDeleteModal.submit();
		assert.notOk(BusinessObjectsPage.boEnhancedDeleteModal.isVisible);
	});

	test('When click on the Business object field, the corresponding modal should be opened', async function (assert) {
		assert.expect(1);
		const businessObject = await this.store.findRecord('business-object', 1000000179);
		setProperties(this, {
			model: businessObject
		});

        stubCurrentAccount(TEST_ACCOUNT);
		await render(hbs`<ModuleBusinessObjects::form @model={{model}} />`);
        await BusinessObjectsPage.fieldList[6].click();

		assert.ok(BusinessObjectsPage.boFieldModal.isVisible);
    });

	async function TestingErrorCases(assert, errors, errorMsg) {
		const errorFlash = spyFlashMessage('danger');
		this.server.put('/api/_/custom_objects/:id', { errors }, 500);

		stubCurrentAccount(TEST_ACCOUNT);
		await render(hbs`<ModuleBusinessObjects::form @model={{model}} />`);

		assert.notOk(errorFlash.calledOnce);
		assert.notOk(errorFlash.calledWith(errorMsg));

		assert.notOk(BusinessObjectsPage.boEditModal.titleErrorVisible);
	}

	test('When edit the Business object title, during the unknown server error the flash message should be shown', async function (assert) {
		assert.expect(3);
		const errorValues = [];
		const errorMsg = this.intl.t('fs.errors.something_went_wrong');

		await TestingErrorCases.call(this, assert, errorValues, errorMsg);
	});

	test('When save the Business object, error with different error codes [duplicate_value]', async function (assert) {
		assert.expect(3);
		const errorValues = [{ code: 'duplicate_value', field: "dropdown" }];
		const errorMsg = `${this.intl.t(`fs.this`)} ${errorValues[0].field} ${this.intl.t('fs.validation.duplicate_value')}`;

		await TestingErrorCases.call(this, assert, errorValues, errorMsg);
	});

	test('When save the Business object, error with different error codes [invalid_number]', async function (assert) {
		assert.expect(3);
		const errorValues = [{ code: 'invalid_number', field: "dropdown" }];
		const errorMsg = `${this.intl.t(`fs.this`)} ${errorValues[0].field} ${this.intl.t('fs.business_objects.errors.invalid_number')}`;

		await TestingErrorCases.call(this, assert, errorValues, errorMsg);
	});

	test('When save the Business object, error with error message', async function (assert) {
		assert.expect(3);
		const errorMsg = "Server is busy";
		const errorValues = [{ detail: { code: 503, message: errorMsg } }];

		await TestingErrorCases.call(this, assert, errorValues, errorMsg);
	});

	test('global_bo flag enabled: Edit is disabled when global business_object is view via local workspace', async function (assert) {
		const TEST_USER = {
			userData: {
				privileged_workspaces: { manage_dispatch_rules: [8] }
			}
		};
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT_WITH_FEATURE);
		window.localStorage.setItem('storage:custom-object', JSON.stringify({ workspaceInfo : {'id': '2', 'name': 'IT'} }));

		await render(hbs`<ModuleBusinessObjects::form @model={{this.model}} />`);

		assert.dom('[data-test-id="back-to-link"]').containsText(this.intl.t('fs.business_objects.back_to_ws', { workspace_name: 'IT' }));
		assert.dom('[data-test-id="back-to-link"]').hasAttribute('href', '/ws/2/a/admin/custom_objects');
		assert.dom('[data-test-id="back-to-link"] i').hasClass('ficon-arrow-left-4');
		assert.dom('[data-test-id="bo-fields-tab"] .add-object-field').doesNotExist('Add field button should not be visible');
	});
});

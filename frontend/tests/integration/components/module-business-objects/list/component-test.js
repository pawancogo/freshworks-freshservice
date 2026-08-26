import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled, waitUntil, click } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import BusinessObjectsPage from 'freshservice/tests/pages/components/module-business-objects/list'
import businessObjectFixtures from 'freshservice/mirage/fixtures/business-objects';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { PER_PAGE } from 'freshservice/constants/business-object-constants';
import resetStorages from 'ember-local-storage/test-support/reset-storage';

const TEST_ACCOUNT = {
	features: ['business_object']
}

const TEST_USER = {
	isPlayGod: true,
}

const MOCK_DATA = {
	businessObjects: [{
		title: "BO Object title",
		description: "BO Object description"
	}],
	errors: [
		{
			code: 'duplicate_value',
			field: 'title'
		},
		{
			code: 'invalid_character',
			field: 'title'
		},
		{
			detail: {
				code: 503,
				message: "Server is busy",
			}
		}
	]
}

module('Integration | Component | module-business-objects | list', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			fetch: this.owner.lookup('service:fetch'),
			router: this.owner.lookup('service:router'),
			sinon: getSinonContext(),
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
		this.owner.destroy('service:current-user');
	})

	test('Should render business objects with default elements', async function (assert) {
		await render(hbs`<ModuleBusinessObjects::List />`);

		assert.notOk(BusinessObjectsPage.isKnowMoreButtonVisible);
		assert.notOk(BusinessObjectsPage.isAddNewButtonVisible);
		assert.ok(BusinessObjectsPage.isDowngradeBannerVisible);
		assert.equal(BusinessObjectsPage.downgradeBannerText, this.intl.t('fs.business_objects.bo_downgrade_msg'));

		const businessObjectItems = BusinessObjectsPage.businessObjectItems;
		assert.equal(businessObjectItems.length, 0);
	});

	test('Should show image and description placeholder for empty Business object list', async function (assert) {
		this.server.get('/api/_/custom_objects', { business_objects: [], meta: { count: 0 } }, 200);

		await render(hbs`<ModuleBusinessObjects::List />`);

		assert.equal(BusinessObjectsPage.businessObjectItems.length, 0);
		assert.ok(BusinessObjectsPage.emptyObjects.isImgVisible);
		assert.equal(
			BusinessObjectsPage.emptyObjects.noDataTitle,
			this.intl.t('fs.business_objects.no_data.title') + this.intl.t('fs.business_objects.alias_name')
		);
		assert.notOk(BusinessObjectsPage.emptyObjects.isAddNewButtonVisible);
	});

	test('Should show action elements for an account with feature `business_object`', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		this.server.get('/api/_/custom_objects', { business_objects: [], meta: { count: 0 } }, 200);

		await render(hbs`<ModuleBusinessObjects::List />`);

		assert.ok(BusinessObjectsPage.isAddNewButtonVisible);
	});

	test('Should add a new business object and redirect to details page', async function (assert) {
		this.sinon.stub(this.router, 'transitionTo');
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<ModuleBusinessObjects::List />`);

		await BusinessObjectsPage.clickAddNewButton();
		await BusinessObjectsPage.boFormModal.fillTitle(MOCK_DATA.businessObjects[0].title);
		await BusinessObjectsPage.boFormModal.fillDescription(MOCK_DATA.businessObjects[0].description);

		await BusinessObjectsPage.boFormModal.submit();

		assert.ok(this.router.transitionTo.calledOnce);
		const businessObjects = await this.store.peekAll('business-object');
		assert.ok(
			this.router.transitionTo.calledWithMatch('admin.business_objects.show', businessObjects.lastObject.id),
			"Should call transitionTo with proper arguments"
		);
	});

	test('Should show predefined server error on submit', async function (assert) {
		this.server.post('/api/_/custom_objects', { errors: [] }, 500);
		const errorFlash = spyFlashMessage('danger');
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<ModuleBusinessObjects::List />`);

		await BusinessObjectsPage.clickAddNewButton();
		await BusinessObjectsPage.boFormModal.fillTitle(MOCK_DATA.businessObjects[0].title);
		await BusinessObjectsPage.boFormModal.fillDescription(MOCK_DATA.businessObjects[0].description);

		await BusinessObjectsPage.boFormModal.submit();

		assert.ok(errorFlash.calledOnce);
		assert.ok(
			this.intl.t("fs.errors.something_went_wrong"),
			"Error flash should be called with provided message"
		);
	});

	test('Should show `duplicate_value` error message on submit', async function (assert) {
		this.server.post('/api/_/custom_objects', { errors: [MOCK_DATA.errors[0]] }, 500);
		const errorFlash = spyFlashMessage('danger');
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<ModuleBusinessObjects::List />`);

		await BusinessObjectsPage.clickAddNewButton();
		await BusinessObjectsPage.boFormModal.fillTitle(MOCK_DATA.businessObjects[0].title);
		await BusinessObjectsPage.boFormModal.fillDescription(MOCK_DATA.businessObjects[0].description);

		await BusinessObjectsPage.boFormModal.submit();

		assert.ok(errorFlash.calledOnce);
		assert.ok(
			errorFlash.calledWithMatch(`${this.intl.t(`fs.this`)} ${MOCK_DATA.errors[0].field} ${this.intl.t("fs.validation.duplicate_value")}`),
			"Error flash should be called with provided message"
		)
	});

	test('Should show `invalid_character` error message on submit', async function (assert) {
		this.server.post('/api/_/custom_objects', { errors: [MOCK_DATA.errors[1]] }, 500);
		const errorFlash = spyFlashMessage('danger');
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<ModuleBusinessObjects::List />`);

		await BusinessObjectsPage.clickAddNewButton();
		await BusinessObjectsPage.boFormModal.fillTitle(MOCK_DATA.businessObjects[0].title);
		await BusinessObjectsPage.boFormModal.fillDescription(MOCK_DATA.businessObjects[0].description);

		await BusinessObjectsPage.boFormModal.submit();

		assert.ok(errorFlash.calledOnce);
		assert.ok(
			errorFlash.calledWithMatch(`${this.intl.t(`fs.this`)} ${MOCK_DATA.errors[1].field} ${this.intl.t(`fs.business_objects.errors.${MOCK_DATA.errors[1].code}`)}`),
			"Error flash should be called with provided message"
		)
	});

	test('Should show error message from response detail code on submit', async function (assert) {
		this.server.post('/api/_/custom_objects', { errors: [MOCK_DATA.errors[2]] }, 503);
		const errorFlash = spyFlashMessage('danger');
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<ModuleBusinessObjects::List />`);

		await BusinessObjectsPage.clickAddNewButton();
		await BusinessObjectsPage.boFormModal.fillTitle(MOCK_DATA.businessObjects[0].title);
		await BusinessObjectsPage.boFormModal.fillDescription(MOCK_DATA.businessObjects[0].description);

		await BusinessObjectsPage.boFormModal.submit();

		assert.ok(errorFlash.calledOnce);
		assert.ok(
			errorFlash.calledWithMatch(MOCK_DATA.errors[2].detail.message),
			"Error flash should be called with provided message"
		);
	});

	test('Should show form validation errors on submit', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<ModuleBusinessObjects::List />`);

		await BusinessObjectsPage.clickAddNewButton();
		await BusinessObjectsPage.boFormModal.submit();

		assert.ok(BusinessObjectsPage.boFormModal.titleErrorVisible);
	});

	skip('Should load more business objects on scroll', async function (assert) {
		this.server.createList('business-object', 30);
		stubCurrentAccount(TEST_ACCOUNT);

		//Set a fixed container height so that infinite scroll can be tested.
		await render(hbs`
			<div class="module-container" style="overflow-y: scroll;max-height: 200px;">
				<ModuleBusinessObjects::List />
			</div>`
		);

		await settled();
		const initialRenderedBOCount = BusinessObjectsPage.businessObjectItems.length;

		await BusinessObjectsPage.scrollInfinityLoaderInView();

		await waitUntil(() => {
			return BusinessObjectsPage.businessObjectItems.length === initialRenderedBOCount + PER_PAGE;
		}, { timeout: 2000 });
		assert.ok(true);
	});

	test('it opens delete prompt and deletes the BO on submit, then closes the modal (with flag custom_objects_ux_enhancements)', async function(assert) {
	    stubCurrentAccount({
	      ...TEST_ACCOUNT
	    });
	    setProperties(this, { sinon: getSinonContext() });
	    const successFlashSpy = spyFlashMessage('success');

	    await render(hbs`<ModuleBusinessObjects::List />`);
	    assert.dom('.bo-list-container .bo-list-item:first-child .ember-basic-dropdown-trigger button').exists();

	    assert.step('Clicking list item > dropdown trigger to open the options dropdown');
		await click('.bo-list-container .bo-list-item:first-child .ember-basic-dropdown-trigger button');
		assert.step('Clicking the delete option in the dropdown');
		await click('.basic-dropdown-item.btn-link');
		assert.step('Clicking the confirm delete button in the modal and verifying its success state');
		await click('.delete-bo-modal .btn-danger');
		assert.ok(successFlashSpy.calledOnce, 'Deleted the BO successfully and closed the delete prompt modal');
		assert.verifySteps([
			'Clicking list item > dropdown trigger to open the options dropdown',
			'Clicking the delete option in the dropdown',
			'Clicking the confirm delete button in the modal and verifying its success state'
		]);
	});

	test('Delete option should be hidden when business_object feature is not present', async function(assert) {
		  await render(hbs`<ModuleBusinessObjects::List />`);

		  await click('.bo-list-container .bo-list-item:first-child .ember-basic-dropdown-trigger button');
		  assert.dom('.bo-list-container .bo-list-item:first-child [data-test-id="delete-bo"]').doesNotExist('Delete option should not be available when feature is not available');
	});

	test('Should clear the local storage when new BO is created but the active tab is Global', async function (assert) {
		this.sinon.stub(this.router, 'transitionTo');
		stubCurrentAccount({
			...TEST_ACCOUNT});
		await render(hbs`<ModuleBusinessObjects::List @isGlobal={{true}} @isCurrentWSLocal={{true}} />`);

		await BusinessObjectsPage.clickAddNewButton();
		await BusinessObjectsPage.boFormModal.fillTitle(MOCK_DATA.businessObjects[0].title);
		await BusinessObjectsPage.boFormModal.fillDescription(MOCK_DATA.businessObjects[0].description);

		await BusinessObjectsPage.boFormModal.submit();
		let workflowInfo = JSON.parse(window.localStorage.getItem('storage:custom-object'));

		assert.equal(workflowInfo, null);
	});

	test('Should remove delete option if the global custom object is being viewed in a local workspace', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasOrIsOldSandboxAccount: false
		});
		stubCurrentUser(TEST_USER);

		await render(hbs`<ModuleBusinessObjects::List @isGlobal={{true}} @isCurrentWSLocal={{true}} />`);
		await click('.bo-list-container .bo-list-item:first-child .ember-basic-dropdown-trigger button');
		assert.dom('.bo-list-container .bo-list-item:first-child [data-test-id="delete-bo"]').doesNotExist('Delete option should not be available for Global custom object when viewed from local ws');
	});

	test('Should not show the options dropdown in global custom objects if the account has or is an old sanbox', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasOrIsOldSandboxAccount: true
		});
		stubCurrentUser(TEST_USER);
		await render(hbs`<ModuleBusinessObjects::List @isGlobal={{true}} />`);
		assert.dom('.bo-list-container .bo-list-item:first-child .ember-basic-dropdown-trigger button').doesNotExist('Options dropdown should not be available for Global custom object when feature is not enabled');
	});
});

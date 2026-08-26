import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import Category from 'freshservice/tests/pages/components/module-solutions/category';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import workspaces from 'freshservice/mirage/fixtures/workspaces/list';

const MOCK_DATA = {
	name: 'Solutions',
	description: 'Solutions'
};

const SINGLE_WS = {
	isSingleWsMode: true
};

const PUBLISH_SOLUTIONS_USER = {
	userData: {
		privileged_workspaces: {
			publish_solution: [8, 9, 11]
		}
	}
};

const PUBLISH_SOLUTIONS_USER_SINGLE_WS = {
	userData: {
		privileged_workspaces: {
			publish_solution: [8]
		}
	}
};

const MULTILINGUAL_ACCOUNT = {
	features: ["kbase_multilingual"]
};

module('Integration | Component | module-solutions/category-form', (hooks) => {

	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		this.server.loadFixtures('categories', 'folders');

		this.store = this.owner.lookup('service:store');
		this.store.pushPayload(workspaces);
		this.solutions = this.owner.lookup('service:solutions');
	});

	async function renderComponent(){
		return render(
			hbs`<ModuleSolutions::CategoryForm
				@editCategory={{model}}
				@editAction={{true}}
				@toggleModal={{editCategoryModal}}
				@updateModal={{action updateModal}}
			/>`)
	}

	test('Should render new category form inside modal', async function(assert) {

		setProperties(this, {
			newCategoryModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::CategoryForm @toggleModal={{newCategoryModal}} @updateModal={{action updateModal}} />`);

		assert.ok(Category.newForm.exists);
		assert.ok(Category.newForm.hasFieldName);
		assert.ok(Category.newForm.hasFieldDescription);
		assert.ok(Category.newForm.hasFieldWorkspaceId);
	});

	test('Should save new category form', async function(assert) {
		stubCurrentUser(PUBLISH_SOLUTIONS_USER);
		const successFlash = spyFlashMessage('success');

		setProperties(this, {
			newCategoryModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::CategoryForm @toggleModal={{newCategoryModal}} @updateModal={{action updateModal}} />`);

		await Category.newForm.fillName(MOCK_DATA.name)
		await FormFields.selectSingle('workspaceId', 0);
		await Category.newForm.fillDescription(MOCK_DATA.description).save();
		assert.ok(successFlash.calledOnce);
	});

	test('Should throw 500 error if invalid params found, when saving category', async function(assert) {
		stubCurrentUser(PUBLISH_SOLUTIONS_USER);
		const errorFlashSpy = spyFlashMessage('danger');

		setProperties(this, {
			newCategoryModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::CategoryForm @toggleModal={{newCategoryModal}} @updateModal={{action updateModal}} />`);

		await FormFields.selectSingle('workspaceId', 1);
		await Category.newForm.fillName(500).fillDescription(MOCK_DATA.description).save();
		assert.ok(errorFlashSpy.calledOnce);
	});


	test('Should throw error when saving category with same name', async function(assert) {
		stubCurrentUser(PUBLISH_SOLUTIONS_USER);
		const errorFlashSpy = spyFlashMessage('danger');

		setProperties(this, {
			newCategoryModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::CategoryForm @toggleModal={{newCategoryModal}} @updateModal={{action updateModal}} />`);

		await FormFields.selectSingle('workspaceId', 2);
		await Category.newForm.fillName('Test Category').fillDescription(MOCK_DATA.description).save();

		assert.ok(errorFlashSpy.calledOnce);
	});


	test('Should close modal on cancel click edit/new', async function(assert) {
		const category = await this.store.findRecord('category', 1);

		setProperties(this, {
			newCategoryModal: true,
			editCategoryModal: true,
			model: category,
			updateModal: (...params) => set(this, params[0], params[1]),
		});

		await render(hbs`<ModuleSolutions::CategoryForm @toggleModal={{newCategoryModal}} @updateModal={{action updateModal}} />`);
		await Category.newForm.cancel();
		assert.notOk(Category.newForm.exists);

		await renderComponent();
		await Category.newForm.cancel();
		assert.notOk(Category.newForm.exists);
	});

	test('Should render validation errors on submit without data', async function(assert) {

		setProperties(this, {
			newCategoryModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::CategoryForm @toggleModal={{newCategoryModal}} @updateModal={{action updateModal}} />`);

		await Category.newForm.save();
		assert.ok(Category.newForm.hasErrorName);
	});

	test('Should render edit category form inside modal', async function(assert) {
		const category = await this.store.findRecord('category', 1);

		setProperties(this, {
			editCategoryModal: true,
			model: category,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await renderComponent();

		assert.equal(Category.newForm.nameValue, category.name);
		assert.equal(Category.newForm.descriptionValue, category.description);
	});

	test('Workspace field should not be available for single workspace mode', async function(assert) {
		stubCurrentAccount(SINGLE_WS);

		setProperties(this, {
			newCategoryModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::CategoryForm @toggleModal={{newCategoryModal}} @updateModal={{action updateModal}} />`);

		assert.ok(Category.newForm.exists);
		assert.ok(!Category.newForm.hasFieldWorkspaceId);

	});

	test('Should save new category form with workspaceId', async function(assert) {
		stubCurrentUser(PUBLISH_SOLUTIONS_USER);

		const successFlash = spyFlashMessage('success');

		setProperties(this, {
			newCategoryModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::CategoryForm @toggleModal={{newCategoryModal}} @updateModal={{action updateModal}} />`);

		await Category.newForm.fillName(MOCK_DATA.name);
		await FormFields.selectSingle('workspaceId', 2);
		await Category.newForm.fillDescription(MOCK_DATA.description).save();
		assert.ok(successFlash.calledOnce);

	});

	test('Workspace field should be disabled when user has access to one workspace only', async function(assert) {
		stubCurrentUser(PUBLISH_SOLUTIONS_USER_SINGLE_WS);

		setProperties(this, {
			newCategoryModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::CategoryForm @toggleModal={{newCategoryModal}} @updateModal={{action updateModal}} />`);

		assert.ok(Category.newForm.exists);
		assert.ok(Category.newForm.isFieldWorkspaceIdDisabled);

	});

	test('Should render edit form for category has translations available', async function(assert) {
		stubCurrentAccount(MULTILINGUAL_ACCOUNT);
		const category = await this.store.findRecord('category', 2);

		setProperties(this, {
			editCategoryModal: true,
			model: category,
			'model.translations': {
				"zh-CN": {
						"name": "测试类别",
						"description": ""
				}
			},
			updateModal: (...params) => set(this, params[0], params[1]),
			'solutions.supportedLang': true,
      'solutions.currentLang': 'zh-CN'
		});
		await renderComponent();
		assert.ok(Category.editForm.exists,'Should render the category form as expected');
		assert.equal(Category.editForm.editNameValue, '测试类别', 'should render the translated category name as expected');
		assert.equal(Category.editForm.editDescriptionValue, category.description, 'should render the primary category description when the translated category has no description');
	});

	test('Should render edit form for category has translations unavailable', async function(assert) {
		stubCurrentAccount(MULTILINGUAL_ACCOUNT);
		const category = await this.store.findRecord('category', 1);

		setProperties(this, {
			editCategoryModal: true,
			model: category,
			updateModal: (...params) => set(this, params[0], params[1]),
			'solutions.supportedLang': true,
      'solutions.currentLang': 'zh-CN'
		});
		await renderComponent();
		assert.ok(Category.editForm.exists,'Should render the category form as expected');
		assert.equal(Category.editForm.editNameValue, category.name, 'should render the primary category name when the category has no translations');
		assert.equal(Category.editForm.editDescriptionValue, category.description, 'should render the primary category description when the translated category has no description');
	});

	test('MSP_ENV: Should render form without workspace field', async function(assert) {
		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			msp: true
		})
		setProperties(this, {
			newCategoryModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::CategoryForm @toggleModal={{newCategoryModal}} @updateModal={{action updateModal}} />`);

		assert.ok(Category.newForm.exists, 'renders new form');
		assert.ok(Category.newForm.hasFieldName, 'renders fields');
		assert.ok(Category.newForm.hasFieldDescription, 'renders description field');
		assert.notOk(Category.newForm.hasFieldWorkspaceId, 'Should not render workspace field in MSP account');
	});
});

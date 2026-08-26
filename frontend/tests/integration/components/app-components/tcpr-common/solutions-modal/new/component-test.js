import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import solutionsModalPageObject from 'freshservice/tests/pages/components/app-components/tcpr-common/solution-modal';

module('Integration | Component | app-components/tcpr-common/solutions-modal/new', function(hooks) {
  setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);

	this.renderComponent = async () => {
		await render(hbs `
		{{!-- template-lint-disable block-indentation --}}
		<UiComponents::UiModal
			class="insert-solution-modal"
			data-test-id="insert-solution-modal"
			@renderInPlace				=	{{true}}
			@toggleModal					=	{{true}}
			@closeOnOutsideClick	=	{{false}}
			@showSubmit						=	{{false}}
			@showCancel						=	{{true}}
			@defaultModal					=	{{false}}
			@modalClassBindings		=	"insert-solution-modal"
			@sideModalDirection		=	"right"
			as |modal|>
			<AppComponents::TcprCommon::SolutionsModal::New
				@uiModal						= {{modal}}
				@showBackBtn				= {{true}}
				@handleBack					= {{this.handleBack}}
				@insertSolution			= {{this.insertSolution}}
				@type								= {{this.type}}
				@workspaceId				= {{this.model.workspaceId}}
			/>
		</UiComponents::UiModal>
		`)
		await settled();
	};

	hooks.beforeEach(async function() {
		stubCurrentAccount();

		this.sinon = getSinonContext();
		this.store = this.owner.lookup('service:store');

		let createdProblem = this.server.create('problem');
		this.model = await this.store.findRecord('problem', createdProblem.id, { include: 'requester' });

		this.handleBack = this.sinon.spy();
		this.insertSolution = this.sinon.spy();

		this.type = 1;

		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');
	});

	hooks.afterEach(async function() {
		this.store.unloadAll('problem');
		this.store.unloadAll('article');
		this.store.unloadAll('category');
		this.store.unloadAll('folder');
		this.owner.destroy('service:store');
	});


  test('Should have all fields', async function(assert) {
		await this.renderComponent();

		assert.dom('.insert-solution-modal .ember-modal-header .title').hasText(this.intl.t('fs.solutions.article.form.title'));
		assert.dom('[data-test-field-name="title"]').exists('Title field');
		assert.dom('.new-solution-status-field').exists('Status field');
		assert.dom('[data-test-field-name="description"]').exists('Description field');
		assert.dom('[data-test-field-name="categoryId"]').exists('Category field');
		assert.dom('[data-test-field-name="folderId"]').exists('Folder field');

		let category = await FormFields.getDataForField('categoryId', true);
		let folder = await FormFields.getDataForField('folderId', true);

		assert.equal(category.selected, 'Default Category', 'Category] field is selected with default Category - Default Category');
		assert.equal(folder.selected, 'Default Folder', 'Folder field is selected with default Folder - Default Folder');
  });

	test('On change of category, Folder needs to be resetted', async function(assert) {
		await this.renderComponent();

		let folder = await FormFields.getDataForField('folderId', true);
		assert.equal(folder.selected, 'Default Folder', 'Folder field is selected with default Folder - Default Folder');

		await FormFields.selectSingle('categoryId', '2');
		folder = await FormFields.getDataForField('folderId', true);
		assert.equal(folder.selected, null, 'Folder field reset happen - null');
  });

	test('Should show validation errors on submit without data', async function(assert) {
		await this.renderComponent();

		await solutionsModalPageObject.new.save();

		assert.ok(solutionsModalPageObject.new.hasErrorTitle);
		assert.ok(solutionsModalPageObject.new.hasErrorDescription);
  });

	test('Should be insert new solution on submit', async function(assert) {
		await this.renderComponent();

		await solutionsModalPageObject.new.fillTitle('Test Article');
		await solutionsModalPageObject.new.fillDescription('Test Article Description');

		await solutionsModalPageObject.new.save();

		assert.ok(this.insertSolution.calledOnce);
  });

	test('Should filter categories based on current workspace', async function(assert) {
		this.model.workspaceId = 11;
		stubCurrentAccount({
			temp_features: [],
			isSingleWsMode: false,
			isMultiWorkspaceMode: true,
		});

		await this.renderComponent();
		let category = await FormFields.getDataForField('categoryId', true);
		assert.equal(category.options.length, 2, 'out of 4 categories, 2 categories belongs to workspace with id 11');
	});

	test('Should show error when saving new solution is failed', async function(assert) {
		let dangerFlashSpy = spyFlashMessage('danger');

		await this.renderComponent();

		await solutionsModalPageObject.new.fillTitle('malware');
		await solutionsModalPageObject.new.fillDescription('Test Article Description');

		await solutionsModalPageObject.new.save();

		assert.ok(dangerFlashSpy.calledOnce, 'Solution creation failed with error toaster, as expected, with 500');
  });
});

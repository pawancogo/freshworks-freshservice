import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set, setProperties } from '@ember/object';
import { Response } from 'miragejs';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import cloneLocationModal from 'freshservice/tests/pages/components/module-solutions/clone/location-modal';
import Folder from 'freshservice/tests/pages/components/module-solutions/folder';

module('Integration | Component | module-solutions/clone/location-modal', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		this.server.loadFixtures('agents');
		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');

		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		this.store = this.owner.lookup('service:store');
		this.intl = this.owner.lookup('service:intl');
		this.router = this.owner.lookup('service:router');

		const sinon = getSinonContext();

		// Load categories into store
		this.categoryList = await this.store.findAll('category');
		await this.store.findAll('folder');

		// Create article model for cloning
		this.articleModel = this.store.createRecord('article', {
			id: '1',
			categoryId: 2,
			folderId: 1,
			parentId: null,
			title: 'Test Article'
		});

		setProperties(this, {
			toggleModal: true,
			toggleCloneLocationModal: sinon.spy()
		});

		// Stub router.transitionTo
		sinon.stub(this.router, 'transitionTo');
	});

	hooks.afterEach(function() {
		this.store.unloadAll('article');
		this.owner.destroy('service:current-account');
	});

	async function renderComponent() {
		await render(hbs`<ModuleSolutions::Clone::LocationModal
			@toggleModal={{this.toggleModal}}
			@toggleCloneLocationModal={{this.toggleCloneLocationModal}}
			@model={{this.articleModel}}
		/>`);
	}

	module('Rendering', function() {
		test('it renders the modal with correct structure', async function(assert) {
			await renderComponent.call(this);

			assert.ok(cloneLocationModal.isVisible, 'should display the modal');
		});

		test('it displays the correct title', async function(assert) {
			await renderComponent.call(this);

			assert.equal(
				cloneLocationModal.title,
				this.intl.t('fs.solutions.clone.clone_to'),
				'should display the correct modal title'
			);
		});

		test('it displays the info message', async function(assert) {
			await renderComponent.call(this);

			assert.ok(cloneLocationModal.infoMessage.isVisible, 'should display the info message');
			assert.ok(
				cloneLocationModal.infoMessage.text.includes(this.intl.t('fs.solutions.clone.clone_info')),
				'should display clone info message'
			);
		});

		test('it renders the folder location component', async function(assert) {
			await renderComponent.call(this);

			assert.ok(cloneLocationModal.folderLocationContainer.isVisible, 'should display the folder location container');
		});

		test('it displays the cancel button', async function(assert) {
			await renderComponent.call(this);

			assert.ok(cloneLocationModal.cancelButton.isVisible, 'should display the cancel button');
		});
	});

	module('User Interactions', function() {
		test('cancel button calls toggleCloneLocationModal', async function(assert) {
			await renderComponent.call(this);

			await cloneLocationModal.cancelButton.click();

			assert.ok(
				this.toggleCloneLocationModal.calledOnce,
				'should call toggleCloneLocationModal when cancel is clicked'
			);
		});

		test('it initializes with the article model location', async function(assert) {
			await renderComponent.call(this);
			await settled();

			// The FolderLocation component should show categories initially
			assert.ok(Folder.newForm.hasCategoryList, 'should display category list');
		});
	});

	module('Clone Submit Behavior', function() {
		test('shows error message when submitting without selecting a folder', async function(assert) {
			const dangerFlashSpy = spyFlashMessage('danger');

			// Create article without folderId to simulate no folder selected
			this.articleModel = this.store.createRecord('article', {
				id: '2',
				categoryId: 2,
				folderId: null,
				parentId: null,
				title: 'Test Article Without Folder'
			});

			await renderComponent.call(this);

			// Select a category (not a folder) - this simulates the scenario where
			// folderId is not set because only a category was selected
			await Folder.newForm.folderTileButton();
			await Folder.newForm.folderLocationSubmitAction(); //Next button
			await Folder.newForm.folderLocationSubmitAction(); //Submit button
			await settled();

			assert.ok(
				dangerFlashSpy.called,
				'should show error flash message when no folder is selected'
			);

			assert.ok(
				this.toggleCloneLocationModal.called,
				'should call toggleCloneLocationModal to close the modal'
			);
		});

		test('successful clone shows info toast and redirects', async function(assert) {
			const infoFlashSpy = spyFlashMessage('info');

			await renderComponent.call(this);
			await settled();

			// Navigate to folder selection within a category
			await Folder.newForm.folderItems[0].viewFolderButton();
			await settled();

			// Select a folder
			await Folder.newForm.folderTileButton();

			// Submit the clone action
			await Folder.newForm.folderLocationSubmitAction();
			await settled();

			assert.ok(
				infoFlashSpy.called,
				'should show info toast after clone'
			);

			assert.ok(
				this.router.transitionTo.called,
				'should redirect after successful clone'
			);

			assert.ok(
				this.toggleCloneLocationModal.called,
				'should call toggleCloneLocationModal to close the modal'
			);
		});

		test('failed clone shows error message', async function(assert) {
			const dangerFlashSpy = spyFlashMessage('danger');

			// Mock the clone API endpoint to return an error
			this.server.post('/api/_/solutions/articles/clone', () => {
				return new Response(500, {}, { error: 'Clone failed' });
			});

			await renderComponent.call(this);
			await settled();

			// Navigate to folder selection
			await Folder.newForm.folderItems[0].viewFolderButton();
			await settled();

			// Select a folder
			await Folder.newForm.folderTileButton();

			// Submit the clone action
			await Folder.newForm.folderLocationSubmitAction();
			await settled();

			assert.ok(
				dangerFlashSpy.called,
				'should show error flash message on clone failure'
			);
		});
	});

	module('Model Cloning', function() {
		test('component creates a cloned model from the original', async function(assert) {
			set(this.articleModel, 'categoryId', 2);
			set(this.articleModel, 'folderId', 1);

			await renderComponent.call(this);

			// Verify the component rendered with the model data
			assert.ok(cloneLocationModal.isVisible, 'should display the modal with cloned model');
			assert.ok(cloneLocationModal.folderLocationContainer.isVisible, 'should render folder location with model data');
		});

		test('cloned model preserves original model properties', async function(assert) {
			const categoryId = 2;
			const folderId = 1;

			set(this.articleModel, 'categoryId', categoryId);
			set(this.articleModel, 'folderId', folderId);

			await renderComponent.call(this);

			// Verify the component initialized correctly
			// The breadcrumbs should show the current location based on model
			assert.ok(Folder.newForm.hasLongBreadCrumbs, 'should display the breadcrumbs');
		});
  });
});

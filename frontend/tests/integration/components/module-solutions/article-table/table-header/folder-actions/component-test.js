import { module, test } from 'qunit';
import { set , setProperties} from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Folder from 'freshservice/tests/pages/components/module-solutions/folder';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

const MOCK_DATA = {
	invalid: { name: 'wrong name' },
	update: { description: 'test update' }
};

const SELECT = {
	editFolder: 'fs.solutions.actions.update.folder',
	deleteFolder: 'fs.solutions.actions.delete.folder',
	reorderFolder: 'fs.solutions.folder.reorder'
};

const PRIVILEGES = {
	scoped_privileges: { 0: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], 1: [], 2: [], 3: [] },
	privileges: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution']
}

const MULTILINGUAL_ACCOUNT = {
	features: ["kbase_multilingual"]
}

module('Integration | Component | module-solutions/article-table/table-header/folder-actions', function(hooks) {

	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		stubCurrentUser(PRIVILEGES);
		this.owner.lookup('router:main').setupRouter();

		this.server.loadFixtures('folders', 'categories');
		this.solutions = this.owner.lookup('service:solutions');
		set(this, 'store', this.owner.lookup('service:store'));
		set(this, 'model', await this.store.findRecord('folder', 6));
		await this.store.findRecord('category', this.model.categoryId);
		set(this, 'count', 2);
	});

	test('Should render folder actions component & items under actions dropdown', async function(assert) {
		set(this, 'articleCount', 2);
		set(this, 'folderCount', 2);
		stubCurrentAccount({
      isSolutionFolderHierarchyAllowed: true
    });
		await render(hbs`<ModuleSolutions::ArticleTable::TableHeader::FolderActions @model={{model}} @folderCount={{this.folderCount}} @articleCount={{this.articleCount}}/>`);

		await FormFields.selectBasicDropdown('folder-options', '');
		assert.ok(Folder.actions.exists);
		assert.equal(Folder.actions.itemsCount, 5);
	});

	test('It should not have reorder article and folder options if it doesn`t have more than one records ', async function(assert) {
		set(this, 'articleCount', 1);
		set(this, 'folderCount', 1);

		await render(hbs`
								<ModuleSolutions::ArticleTable::TableHeader::FolderActions
									@model={{model}}
									@articleCount={{this.articleCount}}
									@folderCount={{this.folderCount}} />`);

		assert.dom('[data-test-id="article-reorder-link"]').doesNotExist('Article reorder option does not exist');
		assert.dom('[data-test-id="folder-reorder-link"]').doesNotExist('folder reorder option does not exist');
	});


	test('Should throw validation error on submitting with wrong folder name, close delete modal on cancel, rollback model on discarding folder edit', async function(assert) {

		await render(hbs`<ModuleSolutions::ArticleTable::TableHeader::FolderActions @model={{model}} @articleCount={{count}} />`);

		// throw validation errors
		await FormFields.selectBasicDropdown('folder-options', this.intl.t(SELECT.deleteFolder));
		await Folder.actions.deleteModal.confirmName(MOCK_DATA.invalid.name).submit();
		// close modal on cancel
		assert.equal(Folder.actions.deleteModal.invalidName, 1);
		await Folder.actions.deleteModal.cancel();
		assert.notOk(Folder.actions.deleteModal.exists);
		// rollback attributes on cancel
		await FormFields.selectBasicDropdown('folder-options', this.intl.t(SELECT.editFolder));
		await Folder.newForm.fillDescription(MOCK_DATA.update).cancel();
		assert.notOk(Folder.newForm.exists);
	});

	test('Should delete folder', async function(assert) {
		stubCurrentAccount({
			accountData: {
				freddy_configs: {
					kbase_insights_toggle_eligible: true,
					kbase_insights_config: true
				}
			}
		});
		const successFlash = spyFlashMessage('success');

		await render(hbs`<ModuleSolutions::ArticleTable::TableHeader::FolderActions @model={{model}} @articleCount={{count}} />`);

		await FormFields.selectBasicDropdown('folder-options', this.intl.t(SELECT.deleteFolder));
		await Folder.actions.deleteModal.confirmName(this.model.name).submit();
		assert.ok(successFlash.calledOnce);
	});

	test('Should throw 500, when deletion fails', async function(assert) {
		const errorFlash = spyFlashMessage('danger');

		set(this, 'model', await this.store.findRecord('folder', 7));

		await render(hbs`<ModuleSolutions::ArticleTable::TableHeader::FolderActions @model={{model}} @articleCount={{count}} />`);

		await FormFields.selectBasicDropdown('folder-options', this.intl.t(SELECT.deleteFolder));
		await Folder.actions.deleteModal.confirmName(this.model.name).submit();
		assert.ok(errorFlash.calledOnce);
	});

	test('Should update folder', async function(assert) {
		const successFlash = spyFlashMessage('success');

		await render(hbs`<ModuleSolutions::ArticleTable::TableHeader::FolderActions @model={{model}} @articleCount={{count}} />`);

		await FormFields.selectBasicDropdown('folder-options', this.intl.t(SELECT.editFolder));
		await Folder.newForm.fillDescription(MOCK_DATA.update.description).save();
		assert.ok(successFlash.calledOnce);
	});

	test('Should open reorder modal', async function(assert) {

		stubCurrentAccount({
      isSolutionFolderHierarchyAllowed: true
    });
		set(this, 'folderCount', 2);
		await render(hbs`<ModuleSolutions::ArticleTable::TableHeader::FolderActions
			@model={{this.model}}
			@folderCount={{this.folderCount}} />`);

		await FormFields.selectBasicDropdown('folder-options', this.intl.t(SELECT.reorderFolder));
		assert.dom('[data-test-id="article-folder-reorder-modal"]').exists('Reorder modal opens');
	});

	test('Should not show the reorder buttons for subfolder or articles inside other languages in multilingual account', async function(assert) {
		stubCurrentAccount(MULTILINGUAL_ACCOUNT);
		set(this, 'model', await this.store.findRecord('folder',1));

		setProperties(this,{
			'solutions.currentLang': 'zh-CN',
			'solutions.defaultLang': 'en',
			'solutions.supportedLang': true,
		});

		await render(hbs`<ModuleSolutions::ArticleTable::TableHeader::FolderActions  @model={{this.model}}/>`);

		await FormFields.selectBasicDropdown('folder-options');
		assert.notOk(Folder.folderActions.folderReorder, 'Should not show Folder reorder button');
		assert.notOk(Folder.folderActions.articleReorder, 'Should not show Article reorder button');
	});
});

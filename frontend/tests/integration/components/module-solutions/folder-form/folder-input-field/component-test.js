import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { set } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import workspaces from 'freshservice/mirage/fixtures/workspaces/list';
import Folder from 'freshservice/tests/pages/components/module-solutions/folder';

const FOLDER_HIERARCHY_ACCOUNT = {
	isSolutionFolderHierarchyAllowed: true
}
const NON_FOLDER_HIERARCHY_ACCOUNT = {
  isSolutionFolderHierarchyAllowed: false
}

module('Integration | Component | module-solutions/folder-form/folder-input-field', function(hooks) {

  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function() {
    this.server.loadFixtures('categories');
    this.server.loadFixtures('folders');
    this.server.loadFixtures('articles');
    set(this, 'store', this.owner.lookup('service:store'));
    this.categoryList = await this.store.findAll('category');

    this.store.pushPayload(workspaces);
    this.article = await this.store.createRecord('article', {});
  });

  async function renderComponent(){
    stubCurrentAccount(FOLDER_HIERARCHY_ACCOUNT);
      await render(hbs`
			<ModuleSolutions::FolderForm::FolderInputField
			  @model={{this.article}}
			  @isExternalArticle={{true}}
			/>`);
  }

  test('Should render folder location input field for a new article', async function(assert) {
    await renderComponent();

    assert.ok(Folder.articleLocationFields.hasArticleLocationField,'Should render the folder location field correctly while creating a new Article');
  });

  test('Should not render folder location field for a non folder hierarchy account', async function(assert) {
    stubCurrentAccount(NON_FOLDER_HIERARCHY_ACCOUNT);
      await render(hbs`
			<ModuleSolutions::FolderForm::FolderInputField
			  @model={{this.article}}
			  @isExternalArticle={{true}}
			/>`);
      
    assert.notOk(Folder.articleLocationFields.hasArticleLocationField,'Shoud not render the location field');
  });

  test('Should display the folder location in location field for a new article which located in exist folder', async function(assert) {
    this.set('article.categoryId', 2);
    this.set('article.folderId', 1);
    await renderComponent();

    assert.ok(Folder.locationField.selectedLocationButton,'Should render the folder location field for created article.');
    assert.equal(Folder.locationField.getFolderLocationValue,'Test Category > Test Folder','Should display the correct folder location for created article.');
  });

  test('Should render the folder location form for a new article', async function(assert) {
    await renderComponent();

    await Folder.locationField.clickFolderLocationBtn();
    assert.ok(Folder.newForm.hasCategoryList,'Should display all categories correctly');
  });

  test('Should display the correct folder location for an exist article', async function(assert) {
    this.article = await this.store.findRecord('article',1);
    await renderComponent();
  
    assert.equal(Folder.locationField.getFolderLocationValue,'Test Category > Test Folder','Should get the correct folder name as expected');
  });
  
});
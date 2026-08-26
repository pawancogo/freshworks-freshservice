
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, waitFor } from '@ember/test-helpers';
import { set } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import workspaces from 'freshservice/mirage/fixtures/workspaces/list';
import Folder from 'freshservice/tests/pages/components/module-solutions/folder';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module('Integration | Component | module-solutions/folder-form/folder-location', function(hooks) {

  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function() {
    this.server.loadFixtures('agents');
    this.server.loadFixtures('categories');
    this.server.loadFixtures('folders');
    set(this, 'store', this.owner.lookup('service:store'));
    this.categoryList =await this.store.findAll('category');
    this.categories = this.categoryList.filter(category => !category.defaultCategory);

    await this.store.findAll('folder');
    this.store.pushPayload(workspaces);
    this.folder = await this.store.createRecord('folder', {});
    this.article = await this.store.createRecord('article', {});
    stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
		});
  });

  hooks.afterEach(function() {
    this.owner.destroy('service:current-account');
  });

  async function renderComponent(){
		await render(hbs`
    <div id="folder-loc-back-btn-container"></div>
    <div id="folder-form-footer"></div>
    <div class="folder-modal"><div class="ember-modal-body">
      <ModuleSolutions::FolderForm::FolderLocation
          @categories={{this.categories}}
          @model={{this.folder}}
          @showHideHierarchyForm={{true}}
        />
    </div></div>`);
	}

  async function renderComponentWithHideHierarchyFunction(thisContext, model = 'folder'){
    thisContext.set('showHideHierarchyForm', () => {});
    thisContext.set('modelToRender', thisContext[model]);
    await render(hbs`
    <div id="folder-loc-back-btn-container"></div>
    <div id="folder-form-footer"></div>
    <ModuleSolutions::FolderForm::FolderLocation
        @categories={{this.categories}}
        @model={{this.modelToRender}}
        @showHideHierarchyForm={{this.showHideHierarchyForm}}
      />`);
  }

  test('Should render the folder location form', async function(assert) {
    await renderComponent();

    assert.ok(Folder.newForm.hasCategoryList,'Should show all categories correctly');
    assert.ok(Folder.newForm.folderLocationSubmitBtnDisabled,'The submit button should be in a disabled state');
    assert.ok(Folder.newForm.folderItems[0].hasCategoryIcon,'Should render the category icon')
    assert.equal(Folder.newForm.folderItems[0].getListedFolderName,'Test Category','Should display the correct categories given by fixtures')
    assert.ok(Folder.newForm.hasLocationSubmitButton,'Should display the folder location button correctly');
  });

  test('Should highlight the selected item in the list when clicked on the tile', async function(assert) {
    await renderComponent();

    assert.ok(Folder.newForm.folderItems[0].hasFolderName,'Should render the folder tile button correctly');
    await Folder.newForm.folderTileButton();
    assert.ok(Folder.newForm.folderItems[0].isHighlighted,'Should highlight the selected item in the list when clicked on the category or folder'); 
  });

  test('Should render the empty box image if there is no category (or) folder to be shown', async function(assert) {
    await render(hbs`
    <div id="folder-loc-back-btn-container"></div>
    <div id="folder-form-footer"></div>
    <ModuleSolutions::FolderForm::FolderLocation
        @model={{this.folder}}
        @showHideHierarchyForm={{true}}
		/>`);

    assert.ok(Folder.newForm.hasEmptyStateImage,'Should render the empty box correctly'); 
  });

  test('Should render the folders as expected when a category is selected', async function(assert) {
    await renderComponent();

    const folderItem = Folder.newForm.folderItems[0];
    
    await folderItem.viewFolderButton();
    assert.ok(folderItem.hasFolderIcon,'Should render the folder icon');
    assert.ok(folderItem.hasFolderName,'Should display all folders inside the category');
    assert.equal(folderItem.getListedFolderName,'Test Folder','Should get the correct folder name as expected');
  });

  test('Should render the submit button as disabled until select any folder or category', async function(assert) {
    await renderComponent();

    assert.ok(Folder.newForm.folderLocationSubmitBtnDisabled,'Should show the submit button property as disabled before selecting any folder (or) category');
    await Folder.newForm.folderTileButton();
    assert.notOk(Folder.newForm.folderLocationSubmitBtnDisabled,'Should remove the disabled property from the submit button after selected any folder (or) category');
  });

  test('Should select the folder and update the list on double click', async function(assert) {
    await renderComponent();

    const folderItem = Folder.newForm.folderItems[0];

    await folderItem.dblClickFolderButton(); 
    assert.equal(folderItem.getListedFolderName,'Test Folder','Should get the correct folder name as expected');
    assert.ok(folderItem.hasViewFolderButton,'Should display the view folder icon correctly');
    await folderItem.dblClickFolderButton();
    assert.equal(folderItem.getListedFolderName,'Test Subfolder','Should get the correct sub-folder name as expected');
  });

  test('Should return the correct category location when click the submit button without select any folder', async function(assert){
    await renderComponentWithHideHierarchyFunction(this);

    await Folder.newForm.folderTileButton();
    await Folder.newForm.folderLocationSubmitAction();
    assert.equal(this.folder.categoryId, 2,'Should set the expected catecory Id to the folder model');
    assert.equal(this.folder.folderId, null,'The folder id should be null when selected only category');
  });

  test('Should return the correct folder location when click the submit button with folder', async function(assert){
    await renderComponentWithHideHierarchyFunction(this);
      
    await Folder.newForm.folderItems[0].dblClickFolderButton();
    await Folder.newForm.folderTileButton();
    await Folder.newForm.folderLocationSubmitAction();
    assert.equal(this.folder.categoryId, 2,'Should set the expected catecory Id');
    assert.equal(this.folder.parentId, 1,'Should set the expected folder Id');
  });

  test('Should render the breadcrumbs while opening the folder location form', async function(assert) {
    await renderComponent();

    assert.ok(Folder.newForm.hasLongBreadCrumbs,'Should render the breadcrumb button');
    await Folder.newForm.folderItems[0].dblClickFolderButton();
    const breadcrumbValue = [Folder.newForm.breadcrumbItems[0].getBreadcrumbValue, Folder.newForm.breadcrumbItems[1].getBreadcrumbValue];
    assert.deepEqual(breadcrumbValue, ['t:fs.solutions.categories:()', 'Test Category'],'Should display the expected category value correctly');
  });

  test('Should render the back Button and trigger the goBackAction', async function(assert) {
    await renderComponent();

    assert.ok(Folder.newForm.hasGoBackBtn,'Should display the breadcrumb button correctly');
    await Folder.newForm.folderItems[0].dblClickFolderButton();
    await Folder.newForm.goBackAction();
    assert.equal(Folder.newForm.folderItems[0].getListedFolderName,'Test Category','Should display the correct categories given by fixtures');
  });

  test('Should set the location values for an article', async function(assert) {
    await renderComponentWithHideHierarchyFunction(this, 'article');

    await Folder.newForm.folderItems[0].dblClickFolderButton();
    await Folder.newForm.folderTileButton();
    await Folder.newForm.folderLocationSubmitAction();
    assert.equal(this.article.categoryId, 2,'Should added the expected catecory Id to the folder location');
    assert.equal(this.article.folderId, 1,'Should added the expected folder id when select only category for folder location');
  });

  test('Should render the category list while clicking the categorys breadcrumb', async function(assert) {
    await renderComponent();

    await Folder.newForm.folderItems[0].dblClickFolderButton();
    assert.ok(Folder.newForm.hasLongBreadCrumbs,'Should display the breadcrumb for selected category name');
    await Folder.newForm.breadcrumbItems[0].clickBreadcrumb();
    assert.equal(Folder.newForm.folderItems[0].getListedFolderName,'Test Category','Should display the correct category name');
  });

  test('Should render the sub-folders list while clicking the folder breadcrumb which has sub-folders', async function(assert) {
    await renderComponent();

    const folderItem = Folder.newForm.folderItems[0];

    await folderItem.dblClickFolderButton();
    assert.equal(folderItem.getListedFolderName,'Test Folder','Should get the correct folder name as expected');
    await folderItem.dblClickFolderButton();
    assert.equal(folderItem.getListedFolderName,'Test Subfolder','Should get the correct folder name as expected');
    await folderItem.dblClickFolderButton();
    assert.equal(folderItem.getListedFolderName,'Test Childfolder','Should get the correct folder name as expected');
    await Folder.newForm.breadcrumbItems[1].clickBreadcrumb();
    assert.equal(folderItem.getListedFolderName,'Test Subfolder','Should display the folder list inside the folder which is clicked through the breadcrumb')
  });

  test('Should display the correct location path in breadcrumbs with parent folder in the created folder', async function(assert) {
    this.set('folder.parentId', 10);
    this.set('folder.categoryId', 2);
    await renderComponentWithHideHierarchyFunction(this);
    
    const breadcrumbValue = [Folder.newForm.breadcrumbItems[0].getBreadcrumbValue, Folder.newForm.breadcrumbItems[1].getBreadcrumbValue, Folder.newForm.breadcrumbItems[2].getBreadcrumbValue];
    assert.deepEqual(breadcrumbValue, ['t:fs.solutions.categories:()', 'Test Category', 'Test Folder'],'Folder with parent folder id, Since that folder has parent folder we are showing that in the breadcrumbs.');
  });

  test('Should  display the correct location path in breadcrumbs without the parent folder in the created folder', async function(assert) {
    this.set('folder.parentId', 1);
    this.set('folder.categoryId', 2);
    await renderComponentWithHideHierarchyFunction(this);

    const folderItem = Folder.newForm.folderItems[0];
  
    assert.ok(folderItem.isHighlighted,'Should active the highlighted class properly, when click any category or folder'); 
    assert.equal(folderItem.getListedFolderName,'Test Folder','Should get the correct folder name as expected');
    const breadcrumbValue = [Folder.newForm.breadcrumbItems[0].getBreadcrumbValue, Folder.newForm.breadcrumbItems[1].getBreadcrumbValue];
    assert.deepEqual(breadcrumbValue, ['t:fs.solutions.categories:()', 'Test Category'], 'Folder with parent folder id, the parent folder doesnot have parent folder.So we donot need to show the selected folder here.');
  });

  test('It should display submit button text correctly in article form', async function(assert) {
    await renderComponentWithHideHierarchyFunction(this, 'article');

    assert.equal(Folder.newForm.submitButtonText, this.intl.t('fs.common.next'), 'Should display Next');

    const folderItem = Folder.newForm.folderItems[0];
    await folderItem.dblClickFolderButton(); 
    assert.equal(Folder.newForm.submitButtonText, this.intl.t('fs.common.confirm'), 'Should display Confirm');
  });

  test('It should display list of folder with lazy loading', async function(assert) {
    this.server.createList('folder', 50, {category_id: 2});
    await renderComponent(this);

    const folderItem = Folder.newForm.folderItems[0];
    
    await folderItem.viewFolderButton();
    assert.equal(Folder.numEntries, 25 , 'First 25 folders are displayed successfully');

    let loader = await waitFor('.infinity-loader');
		await loader?.scrollIntoView();
    await new Promise(resolve => setTimeout(resolve, 2000));

    assert.equal(Folder.numEntries, 50 , 'Next 25 folders are displayed successfully');
  });

  test('Should preserve parentId when submitting with pre-selected folder without re-clicking', async function(assert) {
    this.set('folder.parentId', 1);
    this.set('folder.categoryId', 2);
    await renderComponentWithHideHierarchyFunction(this);

    await Folder.newForm.folderLocationSubmitAction();
    assert.equal(this.folder.parentId, 1, 'Should preserve the parentId when submitting without re-selecting');
  });

  test('Should preserve folderId for article when submitting with pre-selected folder without re-clicking', async function(assert) {
    this.set('article.folderId', 1);
    this.set('article.categoryId', 2);
    await renderComponentWithHideHierarchyFunction(this, 'article');

    await Folder.newForm.folderLocationSubmitAction();
    assert.equal(this.article.folderId, 1, 'Should preserve the folderId when submitting without re-selecting');
  });

});

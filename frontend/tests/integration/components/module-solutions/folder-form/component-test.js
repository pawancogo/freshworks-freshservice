
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import Folder from 'freshservice/tests/pages/components/module-solutions/folder';

import workspaces from 'freshservice/mirage/fixtures/workspaces/list';

const MULTILINGUAL_ACCOUNT = {
	features: ['kbase_multilingual'],
  isSolutionFolderHierarchyAllowed: true
};

module('Integration | Component | module-solutions/folder-form', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function() {
    this.server.loadFixtures('agents');
    this.server.loadFixtures('categories');
    this.server.loadFixtures('folders');
    set(this, 'store', this.owner.lookup('service:store'));
    set(this, 'solutions', this.owner.lookup('service:solutions'));
    this.store.pushPayload(workspaces);
  });


  test('It renders form without solution_folder_hierarchy_allowed feature', async function(assert) {
    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`
    <div id="folder-form-footer"></div>
    <ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} 
    />`);

    assert.dom('[data-test-id="folder-modal-title"]').hasText(this.intl.t('fs.solutions.actions.create.folder'));
    assert.dom('[data-test-field-name="categoryId"]').exists('Category field exists');
    assert.dom('[data-test-button="folder-back-button"]').doesNotExist();
  });

  test('It has modal title with solution_folder_hierarchy_allowed feature', async function(assert) {
    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    stubCurrentAccount({
      isSolutionFolderHierarchyAllowed: true
    });
    await render(hbs`
    <div id="folder-form-footer"></div>
    <ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}}
    />`);


    assert.dom('[data-test-id="folder-loaction-field"]').exists('Location fiels is exist');

    await click('.select-folder-button');
    assert.dom('[data-test-id="folder-modal-title"]').hasText(this.intl.t('fs.solutions.folder.form.folder_location'));
    assert.dom('[data-test-button="folder-back-button"]').exists();
  });

  test('Should render new folder with default fields', async function(assert) {
    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });
    stubCurrentAccount({ isSolutionFolderHierarchyAllowed: false });

    await render(hbs`
    <div id="folder-form-footer"></div>
    <ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}}
    />`);

    assert.ok(Folder.newForm.exists);
    assert.ok(Folder.newForm.hasFieldName);
    assert.ok(Folder.newForm.hasFieldDescription);
    assert.ok(Folder.newForm.hasFieldCategoryId);
    assert.ok(Folder.newForm.hasFieldManageByGroupIds);
    assert.ok(Folder.newForm.hasFieldVisibility);
  });

  test('Should render edit folder form', async function(assert) {
    stubCurrentAccount({
      features: ['solution_approvals'],
      isSolutionFolderHierarchyAllowed: true
    });

    const editFolder = await this.store.findRecord('folder', 1);
    await this.store.findRecord('category', editFolder.categoryId);

    setProperties(this, {
      editFolderModal: true,
      model: editFolder,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);
    assert.dom('[data-test-id="folder-modal-title"]').hasText(this.intl.t('fs.solutions.actions.update.folder'));
  });

  test('Should revert changes when click the cancel button with secondary language', async function(assert) {
    stubCurrentAccount(MULTILINGUAL_ACCOUNT);

    const editFolder = await this.store.findRecord('folder', 2);
    await this.store.findRecord('category', editFolder.categoryId);

    setProperties(this, {
      editFolderModal: true,
      model: editFolder,
      'model.translations': {
        'es': {
          name: 'test es name',
          description: 'test es description'
        }
      },
      updateModal: (...params) => set(this, params[0], params[1]),
      'solutions.currentLang': 'es',
      'solutions.supportedLang': true
    });

    await render(hbs`<ModuleSolutions::FolderForm
      @editFolder={{model}}
      @toggleModal={{editFolderModal}}
      @updateModal={{action updateModal}} />`);

    await Folder.newForm.fillSubLangFolderName('Test input ES folder name');
    await Folder.newForm.cancel();
    assert.notEqual(this.model.translations.es.name, 'Test input ES folder name', 'Should not change the model name as filled in input field');
  });

  test('Should render folder edit form with translations available in MULTILINGUAL_ACCOUNT', async function(assert) {
    stubCurrentAccount(MULTILINGUAL_ACCOUNT);
    
    const editFolder = await this.store.findRecord('folder', 1);
    await this.store.findRecord('category', editFolder.categoryId);

    setProperties(this, {
      editFolderModal: true,
      model: editFolder,
      'model.translations': {
        'es':{
          description: '',
          name: 'es-folder'
        }
      },
      updateModal: (...params) => set(this, params[0], params[1]),
      'solutions.supportedLang': true,
      'solutions.currentLang': 'es'
     });

    await render(hbs`<ModuleSolutions::FolderForm
      @editFolder={{model}}
      @editAction={{true}}
      @toggleModal={{editFolderModal}}
      @updateModal={{action updateModal}} />`);
      
    assert.ok(Folder.newForm.exists, 'Should render the edit folder form');
    assert.equal(Folder.newForm.getSubLangFolderName, 'es-folder', 'should display the sub lang folder name correctly');
  });
  
});
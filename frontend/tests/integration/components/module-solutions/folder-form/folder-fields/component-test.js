
import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click, clearRender, settled } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';
import { t } from 'ember-intl/test-support';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupWindowMock } from 'ember-window-mock';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Folder from 'freshservice/tests/pages/components/module-solutions/folder';
import { defaultCustomTranslations } from "freshservice/tests/data/custom-translations";

import workspaces from 'freshservice/mirage/fixtures/workspaces/list';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import { APPLICABLE_TO_OPTIONS, MSP_VISIBILITY_OPTIONS } from 'freshservice/constants/solutions/folder';

const MOCK_DATA = {
  name: 'Solutions',
  description: 'Solutions',
  categoryId: '1',
  manageByGroupIds: [{id: '1', name: "Support Team"}],
  requesterGroupIds: [{id: '1', value: "Support Team"}],
  departmentIds: [{id: '1', value: "Support Team"}],
  groupIds: [{id: '1', value: "Support Team"}],
  approvalSettings: {
    approverIds: [
      { id: '1', name: "Support" },
      { id: '2', name: 'Test'}
    ]
  }
};

const SELECT = {
  supportTeam: 'Support Team',
  support: 'Support'
};

const FOLDER_HIERARCHY_ACCOUNT = {
	isSolutionFolderHierarchyAllowed: true
}

const ESM_ACCOUNT_MULTI_WS = {
  temp_features: [],
  isMultiWorkspaceMode: true,
  customTranslations: defaultCustomTranslations
};

const MULTILINGUAL_ACCOUNT = {
	features: ["kbase_multilingual"]
};

module('Integration | Component | module-solutions/folder-form/folder-fields', function(hooks) {

  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);
	setupWindowMock(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function() {
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});
		stubCurrentUser(PLAY_GOD_USER);
    this.server.loadFixtures('agents');
    this.server.loadFixtures('categories');
    this.server.loadFixtures('folders');
    set(this, 'store', this.owner.lookup('service:store'));
    await this.store.findAll('category');

    this.store.pushPayload(workspaces);
  });

  hooks.afterEach(function() {
    this.owner.destroy('service:current-account');
  });

  test('Should render new folder with default fields', async function(assert) {
    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);
    assert.ok(Folder.newForm.exists);
    assert.ok(Folder.newForm.hasFieldName);
    assert.ok(Folder.newForm.hasFieldDescription);
    assert.ok(Folder.newForm.hasFieldCategoryId);
    assert.ok(Folder.newForm.hasFieldManageByGroupIds);
    assert.ok(Folder.newForm.hasFieldVisibility);
  });

  test('Should render tooltip for visible field if draft ws category chosen', async function(assert) {
    stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });
    const categoryItem = await this.store.peekRecord('category', 3);
    categoryItem.set('workspaceId', 30);
    await categoryItem.save();
    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);
    await FormFields.selectSingle('categoryId', MOCK_DATA.categoryId);
    assert.ok(Folder.newForm.draftWsPreviewTooltip, 'Insetup tooltip present');
    assert.equal(Folder.newForm.draftWsPreviewTooltipText, 't:fs.solutions.folder.draft_ws_info:("workspace":"Sample IT workspace")', 'Insetup tooltip text matched');
  });


  test('Should render new folder with different visibility fields', async function(assert) {
    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    const visibilityField = await FormFields.getDataForField('visibility', true);
    assert.equal(visibilityField.count, 6);

    await FormFields.selectSingle('visibility', '3');

    assert.ok(Folder.newForm.hasFieldDepartmentIds);
    assert.notOk(Folder.newForm.hasFieldGroupIds);
    assert.notOk(Folder.newForm.hasFieldRequesterGroupIds);

    await FormFields.selectSingle('visibility', '4');

    assert.notOk(Folder.newForm.hasFieldDepartmentIds);
    assert.ok(Folder.newForm.hasFieldGroupIds);
    assert.notOk(Folder.newForm.hasFieldRequesterGroupIds);

    await FormFields.selectSingle('visibility', '5');

    assert.notOk(Folder.newForm.hasFieldDepartmentIds);
    assert.notOk(Folder.newForm.hasFieldGroupIds);
    assert.ok(Folder.newForm.hasFieldRequesterGroupIds);
  });

  test('Should render new folder form with approvals', async function(assert) {
    stubCurrentAccount({ features: ['solution_approvals'] });

    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.addApproval();

    assert.ok(Folder.newForm.hasFieldApproverIds);
    assert.equal(Folder.newForm.hasFieldApprovalType, 3);
  });

  test('Should render new folder form without approvals', async function(assert) {
    stubCurrentAccount();

    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    assert.notOk(Folder.newForm.hasFieldApproverIds);
    assert.equal(Folder.newForm.hasFieldApprovalType, 0);
  });

  test('Should check the disabled class', async function(assert) {
    stubCurrentAccount(MULTILINGUAL_ACCOUNT);

    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
      'solutions': this.owner.lookup('service:solutions'),
      'solutions.supportedLang': true,
      'solutions.currentLang': 'zh-CN'
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    assert.ok(Folder.newForm.isFieldVisibilityDisabled, 'Should render visibility field as disabled');
    assert.ok(Folder.newForm.isFieldCategoryIdDisabled, 'Should render category field as disabled');
    assert.ok(Folder.newForm.isFieldManageByGroupIdsDisabled, 'Should render managed by field as disabled');

  });

  test('Should persist secondary-language folder description across reopen and allow a second save', async function(assert) {
    stubCurrentAccount(MULTILINGUAL_ACCOUNT);

    const successFlash = spyFlashMessage('success');
    // Simple Folder: visibility all (1), manage_by empty (all groups), no approval_settings
    const editFolder = await this.store.findRecord('folder', 6);
    set(editFolder, 'translations', {
      es: {
        name: 'Nombre carpeta ES',
        description: 'Primera descripción ES',
      },
    });

    const solutions = this.owner.lookup('service:solutions');
    setProperties(solutions, {
      supportedLang: ['es'],
      defaultLang: 'en',
      currentLang: 'es',
    });

    setProperties(this, {
      editFolderModal: true,
      model: editFolder,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm
      @editFolder={{model}}
      @editAction={{true}}
      @toggleModal={{editFolderModal}}
      @updateModal={{action updateModal}} />`);

    await Folder.newForm.fillSubLangDescription('Primera descripción ES 1');
    await Folder.newForm.save();
    assert.ok(successFlash.calledOnce, 'First save succeeds');
    assert.equal(
      editFolder.get('translations.es.description'),
      'Primera descripción ES 1',
      'Model has updated Spanish description after first save'
    );
    successFlash.resetHistory();

    await clearRender();

    setProperties(this, {
      editFolderModal: true,
      model: editFolder,
    });

    await render(hbs`<ModuleSolutions::FolderForm
      @editFolder={{model}}
      @editAction={{true}}
      @toggleModal={{editFolderModal}}
      @updateModal={{action updateModal}} />`);

    assert.equal(
      editFolder.get('translations.es.description'),
      'Primera descripción ES 1',
      'Model still has Spanish description on reopen'
    );

    await Folder.newForm.fillSubLangDescription('Primera descripción ES — segunda edición');
    await Folder.newForm.save();
    assert.ok(successFlash.calledOnce, 'Second save after reopen succeeds');
    assert.equal(
      editFolder.get('translations.es.description'),
      'Primera descripción ES — segunda edición',
      'Model has updated Spanish description after second save'
    );
  });

  test('Should throw error when saving folder with same name', async function(assert) {
    const errorFlash = spyFlashMessage('danger');

    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1])
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.fillName('Test Folder');
    await Folder.newForm.fillDescription(MOCK_DATA.description);
    await FormFields.selectSingle('categoryId', MOCK_DATA.categoryId);
    await Folder.newForm.save();

    assert.ok(errorFlash.calledOnce);
  });

  test('Should throw 500 error if invalid params found, when saving folder', async function(assert) {
    const errorFlash = spyFlashMessage('danger');

    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1])
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.fillName(500);
    await Folder.newForm.fillDescription(MOCK_DATA.description);
    await FormFields.selectSingle('categoryId', MOCK_DATA.categoryId);
    await Folder.newForm.save();

    assert.ok(errorFlash.calledOnce);
  });

  test('Should throw error when adding invalid approvers', async function(assert) {
    stubCurrentAccount({ features: ['solution_approvals'] });

    const errorFlash = spyFlashMessage('danger');

    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.fillName(MOCK_DATA.name).fillDescription(MOCK_DATA.description);
    await FormFields.selectSingle('categoryId', MOCK_DATA.categoryId);
    await Folder.newForm.addApproval().selectApprovalTypeAll();
    // selecting invalid approvers
    await FormFields.autocompleteSelectMultiple('approvalSettings.approverIds', MOCK_DATA.approvalSettings.approverIds[1].name, '1');

    const visibilityField = await FormFields.getDataForField('visibility', true);
    const manageByGroupField = await FormFields.getDataForField('manageByGroupIds', true);

    assert.equal(visibilityField.selected.trim(), this.intl.t('fs.common.all'));
    assert.equal(manageByGroupField.count, 0);

    await Folder.newForm.save();

    assert.ok(errorFlash.calledOnce);
  });

  test('Should close modal on cancel click edit/new', async function(assert) {
    const folder = await this.store.findRecord('folder', 1);

    setProperties(this, {
      newFolderModal: true,
      editFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
      model: folder
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);
    await Folder.newForm.cancel();

    assert.notOk(Folder.newForm.exists);

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} @editFolder={{model}} @editAction={{true}} />`);
    await Folder.newForm.cancel();

    assert.notOk(Folder.newForm.exists);
  });

  test('Should render validation errors on submit without data', async function(assert) {
    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.save();

    assert.ok(Folder.newForm.hasErrorName);
  });

  test('Should render validation errors on submit without data, when assign approvers is checked', async function(assert) {
    stubCurrentAccount({ features: ['solution_approvals'] });

    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.addApproval();
    await Folder.newForm.save();

    assert.ok(Folder.newForm.hasErrorName);
    assert.ok(Folder.newForm.hasErrorApproverIds);
    assert.ok(Folder.newForm.hasErrorApprovalType);
  });

  test('Should save new folder form with approvals, visibility as all and manageByGroupIds as all groups', async function(assert) {
    stubCurrentAccount({ features: ['solution_approvals'] });

    const successFlash = spyFlashMessage('success');

    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.fillName(MOCK_DATA.name);
    await Folder.newForm.fillDescription(MOCK_DATA.description);
    await FormFields.selectSingle('categoryId', MOCK_DATA.categoryId);
    await Folder.newForm.addApproval().selectApprovalTypeAll();
    await FormFields.autocompleteSelectMultiple('approvalSettings.approverIds', MOCK_DATA.approvalSettings.approverIds[0].name, '0');

    const visibilityField = await FormFields.getDataForField('visibility', true);
    const manageByGroupField = await FormFields.getDataForField('manageByGroupIds', true);

    assert.equal(visibilityField.selected.trim(), this.intl.t('fs.common.all'));
    assert.equal(manageByGroupField.count, 0);

    await Folder.newForm.save();

    assert.ok(successFlash.calledOnce);
  });

  test('Should save new folder form without approvals, visibility as all and manageByGroupIds as all groups', async function(assert) {
    stubCurrentAccount();

    const successFlash = spyFlashMessage('success');

    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.fillName(MOCK_DATA.name);
    await Folder.newForm.fillDescription(MOCK_DATA.description);
    await FormFields.selectSingle('categoryId', MOCK_DATA.categoryId);

    const visibilityField = await FormFields.getDataForField('visibility', true);
    const manageByGroupField = await FormFields.getDataForField('manageByGroupIds', true);

    assert.equal(visibilityField.selected.trim(), this.intl.t('fs.common.all'));
    assert.equal(manageByGroupField.count, 0);

    await Folder.newForm.save();

    assert.ok(successFlash.calledOnce);
  });

  test('Should save new folder with manageByGroupIds', async function(assert) {
    const successFlash = spyFlashMessage('success');

    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.fillName(MOCK_DATA.name);
    await Folder.newForm.fillDescription(MOCK_DATA.description);
    await FormFields.selectSingle('categoryId', MOCK_DATA.categoryId);
    await FormFields.autocompleteSelectMultiple('manageByGroupIds', MOCK_DATA.groupIds[0].value, '0');
    await Folder.newForm.save();

    assert.ok(successFlash.calledOnce);
  });

  skip('Should save new folder with different visibility, visibility selected is departmentIds', async function(assert) {
    const successFlash = spyFlashMessage('success');

    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.fillName(MOCK_DATA.name);
    await Folder.newForm.fillDescription(MOCK_DATA.description);
    await FormFields.selectSingle('categoryId', MOCK_DATA.categoryId);
    await FormFields.selectSingle('visibility', '3');

    assert.ok(Folder.newForm.hasFieldDepartmentIds);

    await FormFields.autocompleteSelectMultiple('departmentIds', MOCK_DATA.departmentIds[0].value, '0');
    await Folder.newForm.save();

    assert.ok(successFlash.calledOnce);
  });

  test('Should save new folder with different visibility, visibility selected is groupIds', async function(assert) {
    const successFlash = spyFlashMessage('success');

    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.fillName(MOCK_DATA.name);
    await Folder.newForm.fillDescription(MOCK_DATA.description);
    await FormFields.selectSingle('categoryId', MOCK_DATA.categoryId);
    await FormFields.selectSingle('visibility', '4');

    assert.ok(Folder.newForm.hasFieldGroupIds);

    await FormFields.autocompleteSelectMultiple('groupIds', MOCK_DATA.groupIds[0].value, '0');
    await Folder.newForm.save();

    assert.ok(successFlash.calledOnce);
  });

  test('Should save new folder with different visibility, visibility selected is requesterGroupIds', async function(assert) {
    const successFlash = spyFlashMessage('success');

    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.fillName(MOCK_DATA.name);
    await Folder.newForm.fillDescription(MOCK_DATA.description);
    await FormFields.selectSingle('categoryId', MOCK_DATA.categoryId);
    await FormFields.selectSingle('visibility', '5');

    assert.ok(Folder.newForm.hasFieldRequesterGroupIds);

    await FormFields.autocompleteSelectMultiple('requesterGroupIds', MOCK_DATA.requesterGroupIds[0].value, '0');
    await Folder.newForm.save();

    assert.ok(successFlash.calledOnce);
  });

  test('Should render edit folder form with approvals, visibility as all and manageByGroupIds as all groups', async function(assert) {
    stubCurrentAccount({ features: ['solution_approvals'] });

    const editFolder = await this.store.findRecord('folder', 1);

    setProperties(this, {
      editFolderModal: true,
      model: editFolder,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

    assert.ok(Folder.newForm.exists);
    assert.equal(Folder.newForm.getName, editFolder.name);
    assert.equal(Folder.newForm.getDescription, editFolder.description);

    const categoryField = await FormFields.getDataForField('categoryId', true);
    const approverIdsField = await FormFields.getDataForField('approvalSettings.approverIds', true);
    const approvalTypeField = await FormFields.getDataForField('approvalSettings.approvalType', true);

    assert.equal(categoryField.selected.trim(), editFolder.categoryName);
    assert.equal(approverIdsField.selected[0], SELECT.support);
    assert.equal(approvalTypeField.selected.value, editFolder.approvalSettings.approvalType);
    assert.ok(approvalTypeField.selected.checked);
  });

  test('Should render edit folder with approvals, and remove approval config on unchecking Assign Approvers', async function(assert) {
    stubCurrentAccount({ features: ['solution_approvals'] });

    const folder = await this.store.findRecord('folder', 1)

    setProperties(this, {
      editFolderModal: true,
      model: folder,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

    assert.ok(Folder.newForm.exists);

    await Folder.newForm.addApproval();

    assert.notOk(Folder.newForm.hasFieldApproverIds);
    assert.equal(Folder.newForm.hasFieldApprovalType, 0);
  });

  test('Should render edit folder form without approvals, visibility as all and manageByGroupIds as all groups', async function(assert) {
    const editFolder = await this.store.findRecord('folder', 1)

    setProperties(this, {
      editFolderModal: true,
      model: editFolder,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

    assert.ok(Folder.newForm.exists);
    assert.equal(Folder.newForm.getName, editFolder.name);
    assert.equal(Folder.newForm.getDescription, editFolder.description);

    const categoryField = await FormFields.getDataForField('categoryId', true);

    assert.equal(categoryField.selected.trim(), editFolder.categoryName);
  });

  test('Should render edit folder form with manageByGroupIds', async function(assert) {
    const folder = await this.store.findRecord('folder', 1)

    setProperties(this, {
      editFolderModal: true,
      model: folder,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

    const manageByGroupField = await FormFields.getDataForField('manageByGroupIds', true);

    assert.equal(manageByGroupField.selected[0], SELECT.supportTeam);
  });

  test('Should render edit folder form with visibility selected as departmentIds', async function(assert) {
    const folder = await this.store.findRecord('folder', 3)

    setProperties(this, {
      editFolderModal: true,
      model: folder,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

    const departmentField = await FormFields.getDataForField('departmentIds', true);

    assert.equal(departmentField.selected[0], SELECT.supportTeam);
  });

  test('Should render edit folder form with visibility selected as groupIds', async function(assert) {
    const folder = await this.store.findRecord('folder', 4)

    setProperties(this, {
      editFolderModal: true,
      model: folder,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

    const groupField = await FormFields.getDataForField('groupIds', true);

    assert.equal(groupField.selected[0], SELECT.supportTeam);
  });

  test('Should render edit folder form with visibility selected as requesterGroupIds', async function(assert) {
    const folder = await this.store.findRecord('folder', 5);

    setProperties(this, {
      editFolderModal: true,
      model: folder,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

    const requesterGroupField = await FormFields.getDataForField('requesterGroupIds', true);

    assert.equal(requesterGroupField.selected[0], SELECT.supportTeam);
  });

  test('[runme][test-id: 1001] should restore selected groupIds when visibility is reset to original value', async function(assert) {
    const folder = await this.store.findRecord('folder', 4);

    setProperties(this, {
      editFolderModal: true,
      model: folder,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

    let groupField = await FormFields.getDataForField('groupIds', true);
    assert.equal(groupField.selected[0], SELECT.supportTeam, 'preselected group exists before visibility change');

    await FormFields.selectSingle('visibility', '1');
    await settled();
    await FormFields.selectSingle('visibility', '4');
    await settled();

    groupField = await FormFields.getDataForField('groupIds', true);
    assert.equal(groupField.selected[0], SELECT.supportTeam, 'group selection restored after visibility reset');
  });

  test('[runme][test-id: 1002] should restore selected requesterGroupIds when visibility is reset to original value', async function(assert) {
    const folder = await this.store.findRecord('folder', 5);

    setProperties(this, {
      editFolderModal: true,
      model: folder,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

    let requesterGroupField = await FormFields.getDataForField('requesterGroupIds', true);
    assert.equal(requesterGroupField.selected[0], SELECT.supportTeam, 'preselected requester group exists before visibility change');

    await FormFields.selectSingle('visibility', '1');
    await settled();
    await FormFields.selectSingle('visibility', '5');
    await settled();

    requesterGroupField = await FormFields.getDataForField('requesterGroupIds', true);
    assert.equal(requesterGroupField.selected[0], SELECT.supportTeam, 'requester group selection restored after visibility reset');
  });

	test('Should get the existing parent folder values when edit the child folder to parent folder', async function(assert) {
		//This folder is child of Test Folder
		const folder = await this.store.findRecord('folder', 10);
		const successFlash = spyFlashMessage('success');

		stubCurrentAccount(FOLDER_HIERARCHY_ACCOUNT);

		setProperties(this, {
			editFolderModal: true,
			model: folder,
			folderValue: ['Test Category', 'Test Folder'],
			updateModal: (...params) => set(this, params[0], params[1]),
		});

		await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

		await Folder.locationField.updateLocationValue();

		// Clicking the category breadcrumn
		await Folder.newForm.breadcrumbItems[0].clickBreadcrumb();

		// Submitting the form with category as folder location
		await Folder.newForm.folderLocationSubmitAction();

		assert.equal(FormFields.getPSDropdownSelectedTextByName('visibility'), this.intl.t('fs.common.all'), 'Should get the visibility of parent folder');

		await Folder.newForm.save();

		assert.ok(successFlash.calledOnce);
	});

  // ESM Account tests
  test('Should render new folder form with workspace option and field in multi workspace mode', async function(assert) {
    stubCurrentAccount(ESM_ACCOUNT_MULTI_WS);
    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    const visibilityField = await FormFields.getDataForField('visibility', true);
    assert.equal(visibilityField.count, 7, '\'Agents in specific workspaces\' option is available multi workspace mode');

    await FormFields.selectSingle('visibility', '3');

    assert.equal(FormFields.getPSDropdownSelectedTextByName('visibility'), this.intl.t('fs.common.agent_specific_workspaces'));

    assert.ok(Folder.newForm.hasFieldWorkspaceIds, 'Workspace dropdown is visible');

  });

  // TODO: @shenbaga-praburaj
  skip('Should save new folder with different visibility, visibility selected is workspace', async function(assert) {
    const successFlash = spyFlashMessage('success');

    stubCurrentAccount(ESM_ACCOUNT_MULTI_WS);
    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.fillName('Specific workspace');
    await Folder.newForm.fillDescription(MOCK_DATA.description);
    await FormFields.selectSingle('categoryId', MOCK_DATA.categoryId);
    await FormFields.selectSingle('visibility', 3); // select 'Agents in specific workspaces'
    await FormFields.selectSingle('workspaceIds', 2);

    await Folder.newForm.save();

    assert.ok(successFlash.calledOnce);
  });

  test('Should render new folder form with folder location field', async function(assert) {
    stubCurrentAccount({
      ...ESM_ACCOUNT_MULTI_WS,
      isSolutionFolderHierarchyAllowed: true
    });
    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.save();

    assert.ok(Folder.newForm.hasErrorLocation);

    assert.dom('[data-test-id="folder-loaction-field"]').exists('Location fiels is exist');

  });

  test('It should redirect to folder form when click the location field', async function(assert) {
    stubCurrentAccount({
      ...ESM_ACCOUNT_MULTI_WS,
      isSolutionFolderHierarchyAllowed: true
  });
    setProperties(this, {
      newFolderModal: true,
      updateModal: (...params) => set(this, params[0], params[1]),
    });

    await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);

    await Folder.newForm.save();

    assert.ok(Folder.newForm.hasErrorLocation);

    assert.dom('[data-test-id="folder-loaction-field"]').exists('Location fiels is exist');

    await click('.select-folder-button');

    assert.dom('[data-test-id="folder-list"]').exists();

  });

	test('should show portal visibility field when multiportal is enabled', async function(assert) {
		assert.expect(1);
		stubCurrentAccount({
			features: ['multiple_portals_itsm'],
			temp_features: ['esm_multiple_portals_itsm'],
			hasMultiplePortals: true,
			isSolutionFolderHierarchyAllowed: false
		});

		const folder = await this.store.findRecord('folder', 1);
		const category = this.store.peekRecord('category', folder.categoryId);
		category.set('workspaceId', 8);

		this.store.pushPayload({
			'workspaces': [{
				id: 8,
				name: 'HR Admin',
				state: 'active',
				template_type: 'hr',
				support_portals: [
					{ id: 1, name: 'Main Portal' },
					{ id: 2, name: 'HR Portal' }
				]
			}]
		});

		setProperties(this, {
			editFolderModal: true,
			model: folder,
			updateModal: (...params) => set(this, params[0], params[1]),
		});

		await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

		assert.dom('[data-test-field-name="portalAccessMode"]').exists('portal visibility field is rendered when multiportal is enabled');
	});

	test('should reset portalAccessMode and portalIds when categoryId is changed and portal fields are shown', async function(assert) {
		assert.expect(2);
		stubCurrentAccount({
			features: ['multiple_portals_itsm'],
			temp_features: ['esm_multiple_portals_itsm'],
			hasMultiplePortals: true,
			isSolutionFolderHierarchyAllowed: false
		});

		const folder = await this.store.findRecord('folder', 1);
		const category = this.store.peekRecord('category', folder.categoryId);
		category.set('workspaceId', 8);

		set(folder, 'portalAccessMode', 'specific');
		set(folder, 'portalIds', [1, 2]);

		setProperties(this, {
			editFolderModal: true,
			model: folder,
			updateModal: (...params) => set(this, params[0], params[1]),
		});

		await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

		await FormFields.selectSingle('categoryId', '2');

		assert.equal(folder.portalAccessMode, 'all', 'portalAccessMode resets to all when categoryId changes');
		assert.equal(folder.portalIds.length, 0, 'portalIds are cleared when categoryId changes');
	});

	test('should clear portalIds when portalAccessMode is changed to non-specific value', async function(assert) {
		assert.expect(1);
		stubCurrentAccount({
			features: ['multiple_portals_itsm'],
			temp_features: ['esm_multiple_portals_itsm'],
			hasMultiplePortals: true,
			isSolutionFolderHierarchyAllowed: false
		});

		const folder = await this.store.findRecord('folder', 1);
		set(folder, 'portalAccessMode', 'specific');
		set(folder, 'portalIds', [1, 2]);

		setProperties(this, {
			editFolderModal: true,
			model: folder,
			updateModal: (...params) => set(this, params[0], params[1]),
		});

		await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

		assert.equal(folder.portalIds.length, 0, 'portalIds are cleared when portalAccessMode is not specific');
	});

	module('Folder form in MSP account', function(hooks) {
		hooks.beforeEach(function() {
			stubCurrentAccount({
				isSingleWsMode: true,
				msp: true,
				mode: 'msp',
				isMultiWorkspaceMode: false,
				isSolutionFolderHierarchyAllowed: true
			});

			this.server.loadFixtures('workspaces');
			this.store.pushPayload({'workspaces': this.server.db.workspaces});
		});

		hooks.afterEach(async function() {
			this.store.unloadAll('workspace');
		});

		test('MSP_ENV: should render new folder form with specific clients field', async function(assert) {
			setProperties(this, {
				newFolderModal: true,
				updateModal: (...params) => set(this, params[0], params[1]),
			});

			await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);
			assert.expect(3 + APPLICABLE_TO_OPTIONS.length);
			assert.equal(Folder.newForm.applicableToField.label.text, `${t('fs.solutions.folder.form.applicable_to')} *`, 'Renders applicable to field');
			const applicableToOptions = Folder.newForm.applicableToField.options;
			assert.equal(applicableToOptions.length, APPLICABLE_TO_OPTIONS.length, 'Renders applicable to field options');
			applicableToOptions.forEach((option, index) => {
				assert.equal(option.text, APPLICABLE_TO_OPTIONS[index].value, 'Renders applicable to field option');
			});
			assert.ok(applicableToOptions[0].input.checked, 'All clients is selected by default');
		});

		test('MSP_ENV: should render specific clients field', async function(assert) {
			setProperties(this, {
				newFolderModal: true,
				updateModal: (...params) => set(this, params[0], params[1]),
			});

			await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);
			const applicableToOptions = Folder.newForm.applicableToField.options;

			await applicableToOptions[1].input.click();
			assert.equal(Folder.newForm.specificClientsField.label.text, `${t('fs.common.Clients')} *`, 'Renders specific clients field');

			await Folder.newForm.specificClientsField.dropdown.input.click();
			await Folder.newForm.specificClientsField.dropdown.input.fillIn('Test');
			assert.ok(Folder.newForm.specificClientsField.dropdown.options.list.length, 'Dropdown options are rendered');
			await Folder.newForm.specificClientsField.dropdown.options.list[0].click();

			assert.ok(Folder.newForm.specificClientsField.dropdown.selectedOption.text, 'Selected option is rendered');
		});

		test('MSP_ENV: should render visibility options based on applicable to field selection', async function(assert) {
			setProperties(this, {
				newFolderModal: true,
				updateModal: (...params) => set(this, params[0], params[1]),
			});

			await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);
			const applicableToOptions = Folder.newForm.applicableToField.options;
			assert.equal(Folder.newForm.visibilityField.label.text, t('fs.solutions.folder.form.visibility_label'), 'Renders visibility field');
			const visibilityField = await FormFields.getDataForField('visibility', true);
			assert.equal(visibilityField.count, MSP_VISIBILITY_OPTIONS.length, 'Renders visibility field options');

			await applicableToOptions[1].input.click();
			const visibilityFieldAfterApplicableToChange = await FormFields.getDataForField('visibility', true);
			assert.equal(visibilityFieldAfterApplicableToChange.count, 4, 'Renders visibility field options based on applicable to field selection');
			assert.equal(visibilityFieldAfterApplicableToChange.selected, visibilityFieldAfterApplicableToChange.options[0], 'Default visibility is selected as Logged in users');

			await applicableToOptions[0].input.click();
			const visibilityFieldAfterApplicableToChange2 = await FormFields.getDataForField('visibility', true);
			assert.equal(visibilityFieldAfterApplicableToChange2.count, MSP_VISIBILITY_OPTIONS.length, 'Renders visibility field options based on applicable to field selection');
			assert.equal(visibilityFieldAfterApplicableToChange2.selected, visibilityFieldAfterApplicableToChange2.options[0], 'Default visibility is selected as All clients');
		});

		test('MSP_ENV: should clear selected contact groups if any selected specific clients is removed', async function(assert) {
			setProperties(this, {
				newFolderModal: true,
				updateModal: (...params) => set(this, params[0], params[1]),
			});
			window.WorkspaceStrategiesUtils = {
				getsearchVisiblityStrategy: function () {
					return 2;
				}
			}

			await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);
			const applicableToOptions = Folder.newForm.applicableToField.options;

			await applicableToOptions[1].input.click();
			assert.equal(Folder.newForm.specificClientsField.label.text, `${t('fs.common.Clients')} *`, 'Renders specific clients field');

			await Folder.newForm.specificClientsField.dropdown.input.click();
			await Folder.newForm.specificClientsField.dropdown.input.fillIn('Test');
			await Folder.newForm.specificClientsField.dropdown.options.list[0].click();

			await Folder.newForm.visibilityField.dropdown.trigger.click();
			await Folder.newForm.visibilityField.dropdown.options.list[3].click(); // select 'contact groups'

			// select a contact group
			await Folder.newForm.contactGroupsField.dropdown.input.click();
			await Folder.newForm.contactGroupsField.dropdown.input.fillIn('team');
			await Folder.newForm.contactGroupsField.dropdown.options.list[0].click();
			assert.equal(Folder.newForm.contactGroupsField.dropdown.selectedOptions.list.length, 1, 'Contact groups is selected');
			await Folder.newForm.specificClientsField.dropdown.selectedOptions.list[0].removeBtn.click();
			assert.equal(Folder.newForm.contactGroupsField.dropdown.selectedOptions.list.length, 0, 'Selected contact group is cleared when one of the specific clients is removed');
		});

    test('MSP_ENV: should not pass requesterGroupIds in payload when client is removed and visibility is logged in users', async function(assert) {
      // Unload folder 12 so findRecord fetches fresh data from updated Mirage
      const existingFolder = this.store.peekRecord('folder', 12);
      if (existingFolder) {
        this.store.unloadRecord(existingFolder);
      }
  
      this.server.schema.folders.find(12).update({
        visibility: 2,
        applicable_to_workspace_ids: [11, 12],
        requester_group_ids: []
      });
  
      const folder = await this.store.findRecord('folder', 12);
      setProperties(this, {
        editFolderModal: true,
        model: folder,
        updateModal: (...params) => set(this, params[0], params[1]),
      });
      window.WorkspaceStrategiesUtils = { getsearchVisiblityStrategy: () => 2 };
  
      await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);
  
      assert.equal(folder.visibility, '2', 'Folder visibility is set to logged in users');
      assert.equal(folder.applicableToWorkspaceIds.length, 2, 'Folder has 2 specific clients selected');
      assert.equal(folder.requesterGroupIds.length, 0, 'Folder has no requester groups initially');
  
      // Remove one client
      await Folder.newForm.specificClientsField.dropdown.selectedOptions.list[0].removeBtn.click();
  
      // Verify requester_group_ids is not in serialized payload when visibility is logged in users (2)
      // Serializer removeKeys excludes requester_group_ids for visibility 2 - tested in unit/serializers/folder-test.js
      const serializer = this.owner.lookup('service:store').serializerFor('folder');
      const snapshot = folder._createSnapshot();
      const json = serializer.serialize(snapshot);
      assert.notOk('requester_group_ids' in json, 'requester_group_ids is NOT in save payload when visibility is logged in users');
    });
    
     test('MSP_ENV: should not show "All Users" visibility option when editing folder with specific clients selected', async function(assert) {
        const folder = await this.store.findRecord('folder', 12);
        folder.set('applicableTo', '2');
        
        setProperties(this, {
          editFolderModal: true,
          model: folder,
          updateModal: (...params) => set(this, params[0], params[1]),
        });
  
        await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);
  
        const visibilityField = await FormFields.getDataForField('visibility', true);
        const allUsersOption = visibilityField.options.find(opt => opt.includes('All users') || opt.includes('fs.common.all_users'));
        
        assert.notOk(allUsersOption, '"All Users" visibility option is filtered out when specific clients are selected');
        assert.equal(visibilityField.count, MSP_VISIBILITY_OPTIONS.length - 1, 'Visibility options count reduced by 1');
      });
  
      test('MSP_ENV: should visibility change from "All Users" to "Logged in users" when switching to specific clients in new folder', async function(assert) {
        setProperties(this, {
          newFolderModal: true,
          updateModal: (...params) => set(this, params[0], params[1]),
        });
  
        await render(hbs`<ModuleSolutions::FolderForm @toggleModal={{newFolderModal}} @updateModal={{action updateModal}} />`);
        
        const folderModel = this.owner.lookup('service:store').peekAll('folder').firstObject;
        assert.equal(folderModel.visibility, '1', 'Initial visibility is "All Users"');
  
        const applicableToOptions = Folder.newForm.applicableToField.options;
        await applicableToOptions[1].input.click();
        
        assert.equal(folderModel.visibility, '2', 'Visibility auto-changed to "Logged in users"');
        const visibilityField = await FormFields.getDataForField('visibility', true);
        assert.equal(visibilityField.count, MSP_VISIBILITY_OPTIONS.length - 1, '"All Users" option removed from dropdown');
      });
  
      test('MSP_ENV: should visibility change from "All Users" to "Logged in users" when switching to specific clients in edit folder', async function(assert) {
        const folder = await this.store.findRecord('folder', 12);
        folder.set('visibility', '1');
        folder.set('applicableTo', '1');
        
        setProperties(this, {
          editFolderModal: true,
          model: folder,
          updateModal: (...params) => set(this, params[0], params[1]),
        });
  
        await render(hbs`<ModuleSolutions::FolderForm @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);
        
        assert.equal(folder.visibility, '1', 'Initial visibility is "All Users"');
  
        const applicableToOptions = Folder.newForm.applicableToField.options;
        await applicableToOptions[1].input.click();
        
        assert.equal(folder.visibility, '2', 'Visibility auto-changed from "All Users" to "Logged in users"');
      });

		test('MSP_ENV: should clear selected contact groups if specific client option is selected', async function(assert) {
			const folder = await this.store.findRecord('folder', 12);
			setProperties(this, {
				editFolderModal: true,
				model: folder,
				updateModal: (...params) => set(this, params[0], params[1]),
			});

			await render(hbs`<ModuleSolutions::FolderForm  @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

			assert.equal(Folder.newForm.contactGroupsField.dropdown.selectedOptions.list.length, 1, 'Contact groups is selected');

			// select specific clients
			const applicableToOptions = Folder.newForm.applicableToField.options;
			await applicableToOptions[1].input.click(); // select specific clients
			assert.equal(Folder.newForm.contactGroupsField.dropdown.selectedOptions.list.length, 0, 'Selected contact group is cleared when specific clients is selected');
		});

		test('MSP_ENV: should set initial visibility correctly on selection of applicable to', async function(assert) {
			const folder = await this.store.findRecord('folder', 12);
			const initialVisibility = folder.visibility;
			setProperties(this, {
				editFolderModal: true,
				model: folder,
				updateModal: (...params) => set(this, params[0], params[1]),
			});

			await render(hbs`<ModuleSolutions::FolderForm  @editFolder={{model}} @editAction={{true}} @toggleModal={{editFolderModal}} @updateModal={{action updateModal}} />`);

			// select specific clients
			const applicableToOptions = Folder.newForm.applicableToField.options;
			await applicableToOptions[1].input.click(); // select specific clients
			// select visibility
			await Folder.newForm.visibilityField.dropdown.trigger.click();
			await Folder.newForm.visibilityField.dropdown.options.list[1].click();
			assert.notEqual(folder.visibility, initialVisibility, 'Visibility is changed when specific clients is selected');

			await applicableToOptions[0].input.click(); // select all clients
			assert.equal(folder.visibility, initialVisibility, 'Visibility is changed to initial visibility when all clients option is selected');
		});


	});
});


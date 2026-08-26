import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { set } from '@ember/object';
import sinon from 'sinon';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import Folder from 'freshservice/tests/pages/components/module-solutions/folder';

module('Integration | Component | module-solutions/folder-form/folder-fields/location-value', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);

  hooks.beforeEach(async function() {
    this.server.loadFixtures('categories'); 
    this.server.loadFixtures('folders'); 
    set(this, 'store', this.owner.lookup('service:store'));
  });

  test('Should show full location path if the path length is less than or equal to 3', async function(assert) {
    const testFolderName =  ['Parent Folder', 'Child Folder'];
    this.set('folderValue', testFolderName);
    await render(hbs`<ModuleSolutions::FolderForm::FolderFields::LocationValue
    @folderValue={{folderValue}}
    />`);

    assert.ok(Folder.locationField.selectedLocationButton,'Should display the folder location value');
    const expect = testFolderName.join(' > ');
    assert.equal(Folder.locationField.getFolderLocationValue, expect, 'Should display the location value in expected format');
  });

  test('It should show the folder form when clicking the Select Location Button with empty location location', async function(assert) {
    const showHideHierarchyForm = sinon.spy();
    this.set('showHideHierarchyForm', showHideHierarchyForm);
    const testFolderName =  [];
    this.set('folderValue', testFolderName);
    await render(hbs`<ModuleSolutions::FolderForm::FolderFields::LocationValue
    @folderValue={{folderValue}}
    @showHideHierarchyForm = {{showHideHierarchyForm}}
    />`);

    await Folder.locationField.clickFolderLocationBtn();
    assert.ok(showHideHierarchyForm.calledOnceWithExactly(true));
    assert.ok(Folder.locationField.chooseLocationButton,'Should not display the folder location value');
  });
 
  test('Should show location path with ellipsis if the path length is greater than 3', async function(assert) {
    const testFolderName =  [ 'HR Folder', 'Parent Folder','Child Folder','Child 1 Folder' ];
    this.set('folderValue', testFolderName);
    await render(hbs`<ModuleSolutions::FolderForm::FolderFields::LocationValue
    @folderValue={{folderValue}}
    />`);

    assert.ok(Folder.locationField.selectedLocationButton,'Sholud display the folder location value');
    const expect = "HR Folder > Parent Folder > ... > Child 1 Folder";
    assert.equal(Folder.locationField.getFolderLocationValue,expect,'Should display the location value in expected format');
  });
});
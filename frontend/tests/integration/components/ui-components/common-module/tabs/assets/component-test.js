import { A } from '@ember/array';
import { module, skip, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { set, setProperties } from '@ember/object';
import { render, settled, waitFor } from '@ember/test-helpers';

import sinon from "sinon";
import EmberObject from '@ember/object';
import Response from 'ember-cli-mirage/response';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

// setup
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubMarketPlaceAdapter } from 'freshservice/tests/lib/stub-mkp';

// fixtures
import workspaces from 'freshservice/mirage/fixtures/workspaces/list';
import associatedAssets from 'freshservice/mirage/fixtures/associated_assets';

// pages
import Assets from 'freshservice/tests/pages/components/module-tickets/associated-asset';

const ASSET_DATA = associatedAssets.find((app) => app.id === 412);
const FULFILLED_ASSET_DATA = associatedAssets.find((app) => app.id === 415);
const SOFTWARE_ASSET_DATA = associatedAssets.find((app) => app.id === 377);

async function renderAssetComponent() {
  await render(hbs`<UiComponents::CommonModule::Tabs::Assets
    @model={{this.model}}
    @permissions={{this.permissions}}
    @config={{this.config}}
    @linkedAssets={{this.linkedAssets}}
    @module={{this.module}}
    @moduleName={{this.moduleName}}
    @page={{this.moduleName}}
    @canViewCmdb={{this.canViewCmdb}}
    @removeAssetConfirmation= {{this.removeAssetConfirmation}}
    @toggleEditAssetModal= {{this.toggleEditAssetModal}}
    @openEditAssetModal= {{this.openEditAssetModal}}
    @updateTabCount = {{this.updateTabCount}}
    @removeAsset= {{this.removeAsset}} />`);
}

async function renderAssetListComponent() {
  await render(hbs`<UiComponents::CommonModule::Tabs::Assets::AssetList
    @entityModel={{this.model}}
    @permissions={{this.permissions}}
    @config={{this.config}}
    @linkedAssets={{this.linkedAssets}}
    @module={{this.module}}
    @canViewCmdb={{this.canViewCmdb}}
    @removeAsset={{this.removeAsset}}
    @removeAssetConfirmation={{this.removeAssetConfirmation}} />`);
}

async function renderAssetEditComponent() {
  await render(hbs`<UiComponents::CommonModule::Tabs::Assets::AssetEdit
    @linkedAsset={{this.linkedAsset}}
    @toggleAssetModalFlag={{true}}
    @toggleEditAssetModal={{this.toggleEditAssetModal}} />`);
}

function mockCurrentUser() {
	const USER_PRIVILEGE = {
		privileges: ["manage_tickets", "manage_ci", "view_ci"]
	};
	stubCurrentUser(USER_PRIVILEGE);
}

async function getComponentProps(store, props = {}) {
  return {
    model: props.model || await store.findRecord('ticket', 375),
    moduleName: 'ticket',
    permissions: { assets: { create: true, edit: true, delete: true, show: true } },
    removeAssetConfirmation: sinon.spy(),
    toggleEditAssetModal: () => {},
    openEditAssetModal: () => {},
    removeAsset: () => {},
    updateTabCount: () => {},
    config: { moduleName: 'ticket'},
    module: "tickets",
    linkedAssets: A([]),
    canViewCmdb: false,
    ...props
  }
}

module('Integration | Component | ui-components/common-module/tabs/assets', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(async function(){
    this.store = this.owner.lookup('service:store');
    this.moment = this.owner.lookup('service:moment');
    this.moment.setLocale('en');

    this.server.loadFixtures("tickets");
    this.server.loadFixtures("associated_assets");
    this.server.loadFixtures("users");
    this.store.pushPayload(workspaces);
  });

  test('Renders asset list and check for associated assets count', async function(assert) {
    setProperties(this, await getComponentProps(this.store));
    await renderAssetComponent();
    let deptLocContainer = document.querySelectorAll('[data-test-id="dep-loc-container"]');
    assert.ok(Assets.assetTabContentVisible);
    assert.equal(deptLocContainer.length, Assets.catalogItemsCount);
  });

  test('should not show remove asset button if user doesnt have privilege', async function(assert) {
    const USER_PRIVILEGE = {
      privileges: []
    };
    stubCurrentUser(USER_PRIVILEGE);

    setProperties(this, await getComponentProps(this.store, {
      linkedAssets: A([EmberObject.create(ASSET_DATA)]),
      canViewCmdb: true,
      permissions: { assets: { create: true, edit: false, delete: true, show: true } }
    }));
    await renderAssetListComponent();
    assert.ok(Assets.assetList.objectAt(0).isRemovessetDisabled);

  });

  test('should disable remove button if the user does not have privilege', async function(assert) {
    const USER_PRIVILEGE = {
      privileges: []
    };
    stubCurrentUser(USER_PRIVILEGE);

    setProperties(this, await getComponentProps(this.store, {
      linkedAssets: A([EmberObject.create(ASSET_DATA)]),
      canViewCmdb: true,
    }));
    await renderAssetComponent();
    assert.ok(Assets.assetList.objectAt(0).isRemovessetDisabled);
  });

  test('clicking on edit asset should open Edit asset modal and remove on close btn', async function(assert) {

    // Stub currentUser service
    const CURRENT_USER_STUB = {
      timeFormat: '24h'
    };
    stubCurrentUser(CURRENT_USER_STUB);

    const linkedAssets = A([EmberObject.create(FULFILLED_ASSET_DATA)]);
    setProperties(this, await getComponentProps(this.store, {
      linkedAssets,
      canViewCmdb: true,
      linkedAsset: linkedAssets[0]
    }));

    await renderAssetEditComponent();
    assert.ok(Assets.editAssetModalExists);

    await Assets.closeAssetEditModal();
    assert.notOk(Assets.editAssetModalExists);

  });

  skip('clicking on edit asset should open Edit asset modal and asset state should throw generic error', async function(assert) {
    const dangerFlash = spyFlashMessage('danger');

    this.server.get('/api/_/assets/states', () => {
      return new Response(500, {}, {});
    });

    const linkedAssets = A([EmberObject.create(FULFILLED_ASSET_DATA)]);
    setProperties(this, await getComponentProps(this.store, {
      linkedAssets,
      canViewCmdb: true,
      linkedAsset: linkedAssets[0]
    }));

    await renderAssetEditComponent();
    assert.ok(Assets.editAssetModalExists);
    assert.ok(dangerFlash.calledTwice);
  });

  skip('clicking on edit asset should open Edit asset modal and asset state should throw specific error', async function(assert) {
    const dangerFlash = spyFlashMessage('danger');

    this.server.get('/api/_/assets/states', () => {
      return new Response(500, {}, { errors: [{ code: 'access_denied' }] });
    });

    const linkedAssets = A([EmberObject.create(FULFILLED_ASSET_DATA)]);
    setProperties(this, await getComponentProps(this.store, {
      linkedAssets,
      canViewCmdb: true,
      linkedAsset: linkedAssets[0]
    }));
    await renderAssetEditComponent();
    assert.ok(Assets.editAssetModalExists);
    assert.ok(dangerFlash.calledTwice);
  });

  test('assets edit fetch assets details on fetch error', async function(assert) {
    // Stub currentUser service
    const CURRENT_USER_STUB = {
      timeFormat: '24h'
    };
    stubCurrentUser(CURRENT_USER_STUB);
    const dangerFlash = spyFlashMessage('danger');
    this.server.get('/api/_/fulfill_service_request/:id', { errors: [{ status: '500' }] }, 500);

    const linkedAssets = A([EmberObject.create(ASSET_DATA)]);
    setProperties(this, await getComponentProps(this.store, {
      linkedAssets,
      canViewCmdb: true,
      linkedAsset: linkedAssets[0]
    }));
    await renderAssetEditComponent();

    assert.ok(dangerFlash.calledOnce);
  });

  test('update asset details', async function(assert) {
    // Stub currentUser service
    const CURRENT_USER_STUB = {
      timeFormat: '24h'
    };
    stubCurrentUser(CURRENT_USER_STUB);
    const successFlash = spyFlashMessage('success');

    const linkedAssets = A([EmberObject.create(FULFILLED_ASSET_DATA)]);
    setProperties(this, await getComponentProps(this.store, {
      linkedAssets,
      canViewCmdb: true,
      linkedAsset: linkedAssets[0]
    }));

    await renderAssetEditComponent();
    assert.ok(Assets.editAssetModalExists);

    await Assets.selectFirstValueOfTimeDropdown();
    await Assets.searchInDepartment();
    await Assets.clickUpdateFulfilledAsset();

    assert.ok(successFlash.calledOnce);
  });

  test('removing associated asset and software', async function(assert) {
    //Arrange
    const CURRENT_ACCOUNT = {
      features: ['service_catalog'],
      temp_features: ['fulfill_flow_enhancement'],
      currencySymbol: '$',
      dateFormat: '1', // US Date format
      timeFormat: '24h'
    }
		mockCurrentUser();
    stubCurrentAccount(CURRENT_ACCOUNT);

    this.store.pushPayload({'associated-assets': [FULFILLED_ASSET_DATA]});
    const model = await this.store.findRecord('ticket', 375);
    const props = await getComponentProps(this.store, {
      linkedAssets: model.associatedAssets,
      canViewCmdb: true
    })
    setProperties(this, props);

    // Act
    await renderAssetComponent();

    //Assertion
    assert.equal( Assets.assetList.length, 5, "All Assets rendered successfully")

    await Assets.assetList.objectAt(0).clickRemoveAsset();
    assert.equal( Assets.assetList.length, 4, "Asset Removed");

    await Assets.assetList.objectAt(3).clickRemoveAsset();
    assert.equal( Assets.assetList.length, 3, "Software Removed");

  });

  test('Should throw 500 error when we try to remove associated asset', async function (assert) {
    this.server.put('api/_/tickets/:id/detach-asset', {}, 500);
    const failureToastrSpy = spyFlashMessage("danger");
    let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.something_went_wrong");

    //Arrange
    const CURRENT_ACCOUNT = {
      features: ['service_catalog'],
      temp_features: ['fulfill_flow_enhancement'],
      currencySymbol: '$',
      dateFormat: '1', // US Date format
      timeFormat: '24h'
    }
		mockCurrentUser();
    stubCurrentAccount(CURRENT_ACCOUNT);
    this.store.pushPayload({ 'associated-assets': [FULFILLED_ASSET_DATA] });
    const model = await this.store.findRecord('ticket', 375);
    const props = await getComponentProps(this.store, {
      linkedAssets: model.associatedAssets,
      canViewCmdb: true
    })
    setProperties(this, props);

    // Act
    await renderAssetComponent();

    //Assertion
    assert.equal(Assets.assetList.length, 5, "All Assets rendered successfully")

    await Assets.assetList.objectAt(0).clickRemoveAsset();

    assert.equal(Assets.assetList.length, 5, "No Assets are removed");

    assert.equal(
      failureToastrSpy.firstCall.firstArg,
      EXPECTED_TOASTR_MSG,
      "Expected failure toastr is shown"
    );
  });

  test('should be able to remove associated software asset', async function(assert) {
    this.store.pushPayload({'associated-assets': [SOFTWARE_ASSET_DATA]});
    const model = await this.store.findRecord('ticket', 375);
    const props = await getComponentProps(this.store, {
      linkedAssets: model.associatedAssets,
      canViewCmdb: true
    })
    setProperties(this, props);
		mockCurrentUser();
    // Act
    await renderAssetComponent();

    //Assertion
    assert.equal( Assets.assetList.length, 5, "All Assets rendered successfully")
    await Assets.assetList.objectAt(0).clickRemoveAsset();
    assert.equal(Assets.assetList.length, 4, 'Asset removed successfully');
  });

  test('Should throw 500 when we try to remove associated software asset', async function (assert) {
    mockCurrentUser();
		this.server.delete('api/_/fulfill_service_request/:id', {}, 500);
    const failureToastrSpy = spyFlashMessage("danger");
    let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.something_went_wrong");
    this.store.pushPayload({ 'associated-assets': [SOFTWARE_ASSET_DATA] });
    const model = await this.store.findRecord('ticket', 375);
    const props = await getComponentProps(this.store, {
      linkedAssets: model.associatedAssets,
      canViewCmdb: true
    })
    setProperties(this, props);

    // Act
    await renderAssetComponent();

    //Assertion
    assert.equal(Assets.assetList.length, 5, "All Assets rendered successfully")
    await Assets.assetList.objectAt(0).clickRemoveAsset();

    assert.equal(Assets.assetList.length, 5, "No Assets are removed");
    assert.equal(
      failureToastrSpy.firstCall.firstArg,
      EXPECTED_TOASTR_MSG,
      "Expected failure toastr is shown"
    );
  });

  test('Add asset & remove associated asset with non loaner asset flow', async function(assert) {
    mockCurrentUser();
		stubMarketPlaceAdapter();
    let assets = this.server.createList('asset', 2);
    let associatedAssets = this.server.createList('associated-asset', 2);

    this.server.get('/api/_/assets-to-associate', () => {
      return {
        assets: assets,
        meta: { labels: [{ label: 'Name', position: 1, name: 'name' }], total_count: 1 }
      }
    });

    this.server.put('/api/_/tickets/:id/associate_assets', function () {
      return { associated_assets: [associatedAssets], meta: { impact: 'low', urgency: 'high' } }
    });

    const props = await getComponentProps(this.store, { linkedAssets: [], canViewCmdb: true });

    setProperties(this, props);

    await renderAssetComponent();
    await Assets.addAsset();
    await waitFor('.associate-asset-modal');

    await Assets.modalCloseBtn();
    assert.notOk(Assets.assetModalVisible, 'Associate asset modal is closed');

    await Assets.addAsset();
    await waitFor('.associate-asset-modal');
    assert.ok(Assets.assetModalVisible, 'Associate asset modal is visible');

    await Assets.selectAssetFromList();
    await Assets.associateAsset();
    assert.equal(Assets.assetList.length, 5);
    await Assets.assetList.objectAt(0).clickRemoveAsset();
    assert.equal(Assets.assetList.length, 4);
  });

  test('Should throw 500 when we try to associate asset', async function(assert) {
    mockCurrentUser();
		this.server.put('/api/_/tickets/:id/associate_assets', {}, 500);
    const failureToastrSpy = spyFlashMessage("danger");
    let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.something_went_wrong");
    let assets = this.server.createList('asset', 2);
    this.server.get('/api/_/assets-to-associate', () => {
      return {
        assets: assets,
        meta: { labels: [{ label: 'Name', position: 1, name: 'name' }], total_count: 1 }
      }
    });

    const props = await getComponentProps(this.store, { linkedAssets: [], canViewCmdb: true });

    setProperties(this, props);

    await renderAssetComponent();
    await Assets.addAsset();
    await waitFor('.associate-asset-modal');

    await Assets.selectAssetFromList();
    await Assets.associateAsset();
    assert.equal(Assets.assetList.length, 5);

    assert.equal(
      failureToastrSpy.firstCall.firstArg,
      EXPECTED_TOASTR_MSG,
      "Expected failure toastr is shown"
    );
  });

  test('After Removing the last asset, focus will move to add asset button', async function(assert) {
    const CURRENT_ACCOUNT = {
      features: ['service_catalog', 'cmdb'],
      temp_features: ['fulfill_flow_enhancement', 'itam_powered_from_device42'],
      currencySymbol: '$',
      dateFormat: '1',
      timeFormat: '24h'
    }
		mockCurrentUser();
    stubCurrentAccount(CURRENT_ACCOUNT);

    this.server.get('/api/_/tickets/:id/associated_assets', function () {
      return { associated_assets: [ASSET_DATA] }
    });

    const props = await getComponentProps(this.store, { linkedAssets: [], canViewCmdb: true });

    setProperties(this, props);
    await renderAssetComponent();
    document.getElementsByTagName('body')[0].classList.add('keyboard-user'); //keyboard user scroll field to focus

    assert.equal( Assets.assetList.length, 1, "1 Asset are rendered successfully")
    await Assets.assetList.objectAt(0).clickRemoveAsset();
    assert.equal( Assets.assetList.length, 0, "No assets available");

    const addAssetBtn = document.querySelector('[data-id="associate-assets-btn"]');
    assert.equal(document.activeElement, addAssetBtn, "Focus moved to add asset button");

    //MKP: Hiding add associate button using marketplace api
		this.interfaceApi = this.owner.lookup('service:marketplace-interface-api');

    this.interfaceApi.hideAssociateAssetOption({}, 'ticket');
    assert.notOk(Assets.isAddAssetVisible, 'Add asset button is hidden using mkp api');

		this.owner.destroy('service:marketplace-interface-api');
  });

  test('Add asset with replace asset flow', async function(assert) {
		mockCurrentUser();
    let assets = this.server.createList('asset', 2);

    this.server.get('/api/_/assets-to-associate', () => {
      return {
        assets: assets,
        meta: { labels: [{ label: 'Name', position: 1, name: 'name' }], total_count: 1 }
      }
    });

    let model = await this.store.findRecord('ticket', 375);
    set(model, 'isLoanerServiceRequest', true);
    const props = await getComponentProps(this.store, { linkedAssets: [], canViewCmdb: true, model });

    setProperties(this, props);

    await renderAssetComponent();
    await Assets.addAsset();
    await waitFor('.associate-asset-modal');
    await Assets.replaceAssetFromList();
    await Assets.associateAsset();
    assert.ok(Assets.assetModalVisible);
  });

  test('AssetEditForm fetchAssetState shows access_denied flash when assets/states returns access_denied', async function (assert) {
    stubCurrentAccount({ isD42Enabled: false });
    const dangerFlash = spyFlashMessage('danger');

    this.server.get('/api/_/assets/states', () => {
      return new Response(500, {}, { code: 'access_denied' });
    });

    const linkedAssets = A([EmberObject.create(FULFILLED_ASSET_DATA)]);
    setProperties(this, await getComponentProps(this.store, {
      linkedAssets,
      canViewCmdb: true,
      linkedAsset: linkedAssets[0]
    }));

    await renderAssetEditComponent();
    await settled();
    assert.ok(Assets.editAssetModalExists);
    assert.ok(dangerFlash.calledOnce, 'fulfilled_asset_update_access_denied flash shown');
    assert.ok(
      dangerFlash.calledWith(this.intl.t('fs.tickets.assets.fulfilled_asset_update_access_denied')),
      'flash shows fulfilled_asset_update_access_denied message'
    );
  });

  test('AssetEditForm fetchAssetState shows generic error flash when assets/states fails without access_denied', async function (assert) {
    stubCurrentAccount({ isD42Enabled: false });
    const dangerFlash = spyFlashMessage('danger');

    this.server.get('/api/_/assets/states', () => {
      return new Response(500, {}, {});
    });

    const linkedAssets = A([EmberObject.create(FULFILLED_ASSET_DATA)]);
    setProperties(this, await getComponentProps(this.store, {
      linkedAssets,
      canViewCmdb: true,
      linkedAsset: linkedAssets[0]
    }));

    await renderAssetEditComponent();
    await settled();
    assert.ok(Assets.editAssetModalExists);
    assert.ok(dangerFlash.calledOnce, 'something_went_wrong flash shown');
    assert.ok(
      dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')),
      'flash shows something_went_wrong message'
    );
  });
});

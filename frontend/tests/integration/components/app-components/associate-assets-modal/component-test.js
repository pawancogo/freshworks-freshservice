import { module, skip, test } from 'qunit';
import { render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set, setProperties } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import AssociateAsset from 'freshservice/tests/pages/components/app-components/associate-assets-modal/associate-asset';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import AssociateAssetConstant from 'freshservice/constants/app-components/associate-assets';

async function renderComponent() {
    await render(hbs`
        {{#unless this.toggleAssetModel}}
            <button type="button" data-test-id="associate-asset-btn" {{on 'click' (fn (mut this.toggleAssetModel) true) }}>
                {{t "fs.common.associate_assets"}}
            </button>
        {{else}}
            <AppComponents::AssociateAssetsModal
                @onAssetAssociate={{this.onAssetAssociate}}
                @toggleAssetModel={{this.toggleAssetModel}}
                @isMultiSelect={{isMultiSelect}}
                @disableAssetFilter={{this.isLoanerServiceRequest}}
                @hideUsedByColumn={{this.isLoanerServiceRequest}}
                @assetOptionIdToSelect={{this.assetOptionIdToSelect}}
                @filterExistingAssociatedAssets={{this.associatedAssets}}
                @isLoanerSR={{this.isLoanerServiceRequest}}
                @closeAssetModal={{fn (mut this.toggleAssetModel) false}}
                @closeOnOutsideClick={{true}}
                @closeOnEscape={{true}}
                @entityId={{this.entityId}}
                @assetSubType={{this.curAssetSubType}}
                @moduleName={{this.moduleName}}
            />
        {{/unless}}
    `)
}

module('Integration | Component | app-components | associate-assets-modal', function(hooks) {
    setupRenderingTest(hooks)
    setupSinonSandbox(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);

    let sinon;

    hooks.beforeEach(async function () {
        sinon = getSinonContext();
        AssociateAssetConstant.ASSET_TYPE_FIELD_PER_PAGE = 10;
        stubCurrentAccount();
        setProperties(this, {
            isLoanerServiceRequest: false,
            isMultiSelect: true,
            toggleAssetModel: true,
            entityId: 1,
            moduleName: 'ticket',
            curAssetSubType: 'asset'
        });
        this.server.createList('asset-type', 30, 'service');
        this.server.createList('asset', 40);
        this.server.loadFixtures('services');
        this.server.loadFixtures('associated_assets');
    });

    // hooks.afterEach(async function() {
    //     this.server.db['assetTypes'].remove();
    //     this.server.db['asset'].remove();
    // });

    test('should be able to toggle asset associate modal view', async function(assert) {
        set(this, 'toggleAssetModel', false);
        await renderComponent();
        await AssociateAsset.clickShowAssociateAssetBtn();
        assert.ok(AssociateAsset.isAssociateAssetModalVisible, 'Asset associate modal is visible');
        await AssociateAsset.clickAssociateAssetCloseBtn();
        assert.notOk(AssociateAsset.isAssociateAssetModalVisible, 'Asset associate modal is hidden');
    });

    test('should filter asset list based on requester id', async function(assert) {
        const selectedAssetType = this.server.db.assetTypes[0];
        setProperties(this, {
            associatedAssets: [{display_id: 1}],
            assetOptionIdToSelect: selectedAssetType.id
        });
        await renderComponent();
        assert.equal(FormFields.getBasicDropdownSelectedText('asset-type-filter'), selectedAssetType.label, "Asset type is preselected");
    });

    test('should filter services list based on selected service type', async function(assert) {
        const selectedAssetType = this.server.db.assetTypes[0];
        setProperties(this, {
            associatedAssets: [{display_id: 1}],
            assetOptionIdToSelect: selectedAssetType.id
        });
        await renderComponent();
        assert.equal(FormFields.getBasicDropdownSelectedText('asset-type-filter'), selectedAssetType.label, "Asset type is not preselected");
    });

    skip('should trigger asset list search API on search input', async function(assert) {
        const selectedAsset = this.server.db.assets[0],
            fetchService = this.owner.lookup('service:fetch');
        await renderComponent();
        await waitFor(AssociateAsset.tableBodyRow);
        const fetchSpy = sinon.spy(fetchService, 'request');
        await AssociateAsset.assetListSearchInput(selectedAsset.name);
        assert.ok(fetchSpy.calledOnceWithExactly('assets-to-associate?entity=ticket&per_page=30&page=1&entity_id=1&include_meta=true&search_term=' + selectedAsset.name));
    });

    test('should be able to associate asset', async function(assert) {
        const onAssetAssociate = sinon.spy();
        const assetsToAssociate = this.server.db.assets.slice(0, 30).map(asset => ({
            departmentId: null,
            isChecked: true,
            userId: null,
            ...asset,
            asset_id: asset.id
        }));
        set(this, 'onAssetAssociate', onAssetAssociate);
        await renderComponent();
        await waitFor(AssociateAsset.assetTable);
        await AssociateAsset.selectAllAssetList();
        await AssociateAsset.clickAssociateAssetBtn();
        assert.ok(onAssetAssociate.calledOnceWithExactly(assetsToAssociate), 'onAssetAssociate action is called');
    });

    test('should be able to associate impacted service', async function(assert) {
        const onAssetAssociate = sinon.spy();
        const assetsToAssociate = this.server.db.assets.slice(0, 30).map(asset => ({
            departmentId: null,
            isChecked: true,
            userId: null,
            ...asset,
            asset_id: asset.id
        }));
        set(this, 'onAssetAssociate', onAssetAssociate);
        await renderComponent();
        await waitFor(AssociateAsset.assetTable);
        await AssociateAsset.selectAllAssetList();
        await AssociateAsset.clickAssociateAssetBtn();
        assert.ok(onAssetAssociate.calledOnceWithExactly(assetsToAssociate), 'onAssetAssociate action is called');
    });

    test('should be able to toggle configure columns popup', async function(assert) {
        await renderComponent();
        await AssociateAsset.clickConfigureColumnsBtn();
        assert.ok(AssociateAsset.isConfigureColumnsVisible, 'Configure columns popup is visible');
        await AssociateAsset.clickConfigureColumnsBtn();
        assert.notOk(AssociateAsset.isConfigureColumnsVisible, 'Configure columns popup is hidden');
    });

    test('should render empty state view when no assets are available', async function(assert) {
        this.server.schema.assets.all().destroy();
        await renderComponent();
        assert.ok(AssociateAsset.isAssetListEmptyVisible, 'Asset list is empty and empty state view is displayed');
    });

    test('should render empty state view when no impacted services are available', async function(assert) {
        this.server.schema.assets.all().destroy();
        await renderComponent();
        assert.ok(AssociateAsset.isAssetListEmptyVisible, 'Impacted service list is empty and empty state view is displayed');
    });

    test('should be able to search, add and remove asset type field list in column customizer', async function(assert) {
        this.server.createList('asset-type-field', 30);

        const assetDefaultField =  this.server.db.assetTypeFields[0],
            assetTypeField = this.server.db.assetTypeFields.where({ default: false })[0],
            personalizeColumnAPI = sinon.fake.returns({});

        let currentColumnsCount = 0;
        this.server.put('/api/_/asset-associations/personalise-columns', personalizeColumnAPI);
        await renderComponent();

        await AssociateAsset.clickConfigureColumnsBtn();
        currentColumnsCount = AssociateAsset.selectedColumnsCount;
        await AssociateAsset.focusSearchAssetTypeField();

        AssociateAsset.searchAssetTypeField('A'); // should not trigger search since min is 2char
        await AssociateAsset.triggerSearchAssetTypeField({code: 'Enter', which: 13});

        AssociateAsset.searchAssetTypeField('@bc$#'); // should display no search results found
        await AssociateAsset.triggerSearchAssetTypeField({code: 'Enter', which: 13});
        assert.ok(AssociateAsset.assetTypeFieldNoResults, 'Should display no search results found');

        await AssociateAsset.focusSearchAssetTypeField();
        AssociateAsset.searchAssetTypeField('');
        AssociateAsset.searchAssetTypeField(assetTypeField.label);
        await AssociateAsset.triggerSearchAssetTypeField({code: 'Enter', which: 13});
        await AssociateAsset.assetTypeFieldList[0].select(); // select first asset type field
        AssociateAsset.searchAssetTypeField(assetDefaultField.label);
        await AssociateAsset.triggerSearchAssetTypeField({code: 'Enter', which: 13});
        await AssociateAsset.assetTypeFieldList[0].select(); // select first asset type field
        assert.ok(AssociateAsset.selectedColumnsCount, currentColumnsCount + 2, 'Asset type field is added to column customizer');

        await AssociateAsset.removeColConfigBtn();
        assert.ok(AssociateAsset.selectedColumnsCount, currentColumnsCount, 'Asset type field is removed from column customizer');

        await AssociateAsset.updateColConfigBtn();
        assert.ok(personalizeColumnAPI.calledOnce, 'Personalize column API should be called on update');
    });

    test('should be able to search, add and remove service type field and default field list in column customizer', async function(assert) {
        this.server.createList('asset-type-field', 30);

        const selectedAssetType = this.server.db.assetTypes[0];
        set(this, 'selectedAssetType', selectedAssetType);

        const assetDefaultField =  this.server.db.assetTypeFields[0],
            assetTypeField = this.server.db.assetTypeFields.where({ default: false })[0],
            personalizeColumnAPI = sinon.fake.returns({});

        let currentColumnsCount = 0;
        this.server.put('/api/_/asset-associations/personalise-columns', personalizeColumnAPI);
        await renderComponent();

        await AssociateAsset.clickConfigureColumnsBtn();
        currentColumnsCount = AssociateAsset.selectedColumnsCount;
        await AssociateAsset.focusSearchAssetTypeField();

        AssociateAsset.searchAssetTypeField('A'); // should not trigger search since min is 2char
        await AssociateAsset.triggerSearchAssetTypeField({code: 'Enter', which: 13});

        AssociateAsset.searchAssetTypeField('@bc$#'); // should display no search results found
        await AssociateAsset.triggerSearchAssetTypeField({code: 'Enter', which: 13});
        assert.ok(AssociateAsset.assetTypeFieldNoResults, 'Should display no search results found');

        await AssociateAsset.focusSearchAssetTypeField();
        AssociateAsset.searchAssetTypeField('');
        AssociateAsset.searchAssetTypeField(assetTypeField.label);
        await AssociateAsset.triggerSearchAssetTypeField({code: 'Enter', which: 13});
        await AssociateAsset.assetTypeFieldList[0].select(); // select first asset type field
        AssociateAsset.searchAssetTypeField(assetDefaultField.label);
        await AssociateAsset.triggerSearchAssetTypeField({code: 'Enter', which: 13});
        await AssociateAsset.assetTypeFieldList[0].select(); // select first asset type field
        assert.ok(AssociateAsset.selectedColumnsCount, currentColumnsCount + 2, 'Asset type field is added to column customizer');

        await AssociateAsset.removeColConfigBtn();
        assert.ok(AssociateAsset.selectedColumnsCount, currentColumnsCount, 'Asset type field is removed from column customizer');

        await AssociateAsset.updateColConfigBtn();
        assert.ok(personalizeColumnAPI.calledOnce, 'Personalize column API should be called on update');
    });

    test('should be refresh table on asset type change', async function(assert) {
        const getAssetListAPI = sinon.fake.returns({});
        this.server.get('/api/_/assets-to-associate', getAssetListAPI);
        await renderComponent();
        await FormFields.selectSingleByClassName('.asset-type-filter', 2);
        assert.ok(getAssetListAPI.calledTwice, 'Get asset list API should be called on asset type change');
    });

    test('should render radio button if not multiselect', async function(assert) {
        set(this, 'isLoanerServiceRequest', true);
        set(this, 'isMultiSelect', false);
        await renderComponent();
        await AssociateAsset.assetListItems[0].clickRadioButton();
        assert.ok(AssociateAsset.assetListItems[0].isRadioButtonVisible, 'Radio button should be visible if not multiselect');
    });

    test('should fetch asset-type-fields only once', async function(assert) {
        this.server.createList('asset-type-field', 30);
        const defaultFieldsMockReq = sinon.fake.returns({
            default_fields: [
							...this.server.db.assetTypeFields.where({ default : true }),
							{
								ancestry: null,
								label: undefined,
								name: "asset_id",
								type_field_id: 1
							}
						]
        }), typeFieldMockReq = sinon.fake.returns({
            type_fields: this.server.db.assetTypeFields.where({ default : false }).slice(0, 10),
            meta: {
                type_fields_count: 20
            }
        });
        set(this, 'toggleAssetModel', false);
        this.server.get('/api/_/asset-type-fields', (schema, request) => {
            const fieldType = request.queryParams.field_type;
            if ( fieldType === 'default_fields' ) {
                return defaultFieldsMockReq(request.queryParams, schema);
            } else if ( fieldType === 'type_fields' ) {
                return typeFieldMockReq(request.queryParams, schema);
            }
        });
        await renderComponent();
        await AssociateAsset.clickShowAssociateAssetBtn(); // open modal
        await AssociateAsset.clickAssociateAssetCloseBtn(); // close modal
        await AssociateAsset.clickShowAssociateAssetBtn(); // re-open modal
        assert.ok(defaultFieldsMockReq.calledOnce, 'Asset default fields API should be called once');
        assert.ok(typeFieldMockReq.calledTwice, 'Asset type fields API should be called once');
    });

    test('should display error flash message on API call fail', async function(assert) {
        const failureToastr = spyFlashMessage('danger'),
            fetchService = this.owner.lookup('service:fetch'),
            store = this.owner.lookup('service:store'),
            updateColumnConfigurations = sinon.stub();

        sinon.stub(store, 'peekRecord').returns({ updateColumnConfigurations : updateColumnConfigurations });
        updateColumnConfigurations.rejects('API Failure'); // reject the promise
        await renderComponent();
        await AssociateAsset.clickConfigureColumnsBtn();
        await AssociateAsset.removeColConfigBtn();
        await AssociateAsset.updateColConfigBtn();
        assert.ok(failureToastr.calledOnce, 'Failure toastr is displayed on update call fail');
        sinon.stub(fetchService, 'request').returns(Promise.reject());
        await AssociateAsset.clickPageLink();
        assert.ok(failureToastr.calledWithExactly(this.intl.t('fs.common.column_customizer.error_update')), 'Failure toastr is displayed on asset association call fail');
    });

    test('should display error flash message on API call fail for impacted services', async function(assert) {
        const failureToastr = spyFlashMessage('danger'),
            store = this.owner.lookup('service:store'),
            updateColumnConfigurations = sinon.stub();

        setProperties(this, {
            curAssetSubType: 'service',
            assetOptionIdToSelect: '11'
        });
        sinon.stub(store, 'peekRecord').returns({ updateColumnConfigurations : updateColumnConfigurations });
        updateColumnConfigurations.rejects('API Failure'); // reject the promise
        await renderComponent();
        await AssociateAsset.clickConfigureColumnsBtn();
        await AssociateAsset.removeColConfigBtn();
        await AssociateAsset.updateColConfigBtn();
        assert.ok(failureToastr.calledOnce, 'Failure toastr is displayed on update call fail');
        assert.ok(failureToastr.calledWithExactly(this.intl.t('fs.common.column_customizer.error_update')), 'Failure toastr is displayed on asset association call fail');
    });

    test('should be able to associate an asset for a loaner SR', async function(assert) {
        const onAssetAssociate = sinon.spy();
        const selectedAssetType = this.server.db.assetTypes[0];
        setProperties(this, {
            associatedAssets: [{display_id: 1}],
            isLoanerServiceRequest: true,
            isMultiSelect: true,
            assetOptionIdToSelect: selectedAssetType.id,
            onAssetAssociate: onAssetAssociate
        });
        await renderComponent();
        await AssociateAsset.assetListItems[0].clickCheckbox();
        await AssociateAsset.clickSelectAllAssets();
        await AssociateAsset.clickSelectAllAssets();
        await AssociateAsset.clickAssociateAssetBtn();
        assert.ok(onAssetAssociate.calledOnce, 'onAssetAssociate action is called');
    });
})

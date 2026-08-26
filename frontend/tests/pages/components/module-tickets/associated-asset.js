import { clickable, create, collection, isVisible, count, is } from 'ember-cli-page-object';
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import { selectChoose } from 'ember-power-select/test-support';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

export default create({
    assetModalVisible: isVisible('.associate-asset-modal'),
    removeAssetModal: isVisible('.remove-asset-confirm-modal'),
    confirmCancelBtn: clickable('.remove-asset-confirm-modal [data-test-id="modal-cancel"]'),
    confirmRemoveBtn: clickable('.remove-asset-confirm-modal .btn-primary'),
    addAsset: clickable('.associate-assets-btn'),
    isAddAssetVisible: isVisible('.associate-assets-btn'),
    associateAsset: clickable('.associate-asset-modal .btn-primary'),
    modalCloseBtn: clickable('.associate-asset-modal .ember-modal-close'),
    openAssetDropdown: clickable('.asset-type-filter'),
    assetTabContentVisible: isVisible('[data-test-id="linked-assets-tab-container"]'),
    editAssetModalExists: isVisible('[data-test-id="edit-asset-details-form"]'),
	closeAssetEditModal: clickable('[data-test-id="ember-modal-close"]'),
    selectAsset: clickable('[data-test-id="checkbox-cell"]'),
    selectAssetFromList: clickable('[data-test-id="checkbox-cell"] input'),
    replaceAssetFromList: clickable('[data-test-id="asset-list-item"] input'),
    fulfillSubmitBtn: clickable('.fulfill-asset-footer-right-content .btn-primary'),
    softwareAssetsCount: count('[data-test-asset-type="cmdb_application"]'),
    catalogItemsCount: count('[data-test-asset-type="catalog_item"]'),
    assetsCount: count('[data-test-id="linked-assets-list"] [data-test-id="asset-details"]'),
    assetList: collection('[data-test-id="asset-details"]', {
        clickRemoveAsset: clickable('[data-test-id="remove-asset"]'),
        isRemovessetDisabled: is(':disabled', '[data-test-id="remove-asset"]'),
    }),
    clickUpdateFulfilledAsset: clickable("[data-test-id='update-fulfilled-asset']"),
    assetStateFieldExist: isVisible('[data-test-field-name="assetState"]'),
    departmentFieldExist: isVisible('[data-test-field-name="departmentId"]'),
    userFieldExist: isVisible('[data-test-field-name="userId"]'),
    assignedOnFieldExist: isVisible('[data-test-field-name="assignedOn"]'),
    stageFieldExist: isVisible('[data-test-field-name="stage"]'),
    softwareFieldExist: isVisible('[data-test-field-name="software"]'),
    licenseFieldExist: isVisible('[data-test-field-name="license"]'),
    selectFirstValueOfTimeDropdown: async () => {
        const scope = '[data-test-field-name="assignedOn"] .time-picker-wrapper';
        await clickTrigger(scope);
        await selectChoose(`${scope} .ember-power-select-trigger`, '00:00');
    },
    async searchInDepartment() {
        await FormFields.autocompleteSelectMultipleByClassName('autocomplete-field', 'customer', 0);
    }
})
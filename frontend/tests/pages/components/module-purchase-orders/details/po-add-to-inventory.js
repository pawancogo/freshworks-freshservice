import { create, isVisible, clickable, collection, text, fillable } from 'ember-cli-page-object';

export default create({
	isAddToInventoryBtnVisible: isVisible('[data-test-id=po-ati-btn]'),
	openInventoryModal: clickable('[data-test-id=po-ati-btn]'),
	closeInventoryModal: clickable('[data-test-id=ember-modal-close]'),
	inventoryModal: {
		scope: '.ati-list-modal',
		headingText: text('[data-test-id=ati-heading]'),
		subHeadingText: text('[data-test-id=ati-sub-heading]'),
		fillAssetCount: fillable('[data-test-id=ati-form-asset-count]'),
		backToProductDetail: clickable('[data-test-id=ati-back-to-product-detail]'),
		backToProductList: clickable('[data-test-id=ati-back-to-product-list]'),
		productCards: collection('[data-test-id^=ati-product-card-]', {
			name: text('[data-test-id^=ati-product-name-]'),
			status: text('[data-test-id^=ati-product-status-]'),
			count: text('[data-test-id^=ati-product-count-]'),
		}),
		productDetailForm: {
			isVisible: isVisible('[data-test-id=ati-product-details-form]'),
			fillAssetNamePrefix: fillable('[data-test-field-name=name] input'),
			checkUpdateExiting: clickable('[data-test-id=ati-update-existing-radio]'),
			updateExistingCards: collection('[data-test-id^=ati-update-existing-card-]'),
		},
		assetListForm: {
			scope: '[data-test-id=ati-asset-table]',
			assetRows: collection('tbody tr', {
				cells: collection('td', {
					fillInputValue: fillable('input'),
					errorMessage: text('.error-message'),
				})
			})
		},
		moveToAssetDetailsForm: clickable('[data-test-id=next-save-btn]'),
		submitAssets: clickable('[data-test-id=ati-submit-assets]'),
	},
});

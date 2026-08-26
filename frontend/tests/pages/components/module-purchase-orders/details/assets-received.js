import { create, isVisible, clickable, collection, text } from 'ember-cli-page-object';
import { find } from "@ember/test-helpers";

export default create({
	isNoAssetsFoundImgVisible: isVisible('[data-test-id=no-assets-found-img]'),
	noAssetFoundLabel: text('[data-test-id=no-assets-found-label]'),
	selectedAssetType: text('[data-test-id=po-product-type-dd] .ember-basic-dropdown-trigger'),
	openAssetTypeDropdown: clickable('[data-test-id=po-product-type-dd] .ember-basic-dropdown-trigger'),
	assetTypeOptions: collection('[data-test-id^=product-type-item-]'),
	assetReceivedListTitle: text('[data-test-id=assets-received-list-title]'),
	assetReceivedCards: collection('[data-test-id^=received-asset-card-]', {
		workspaceLogoText: text('[data-test-id=ws-logo]'),
		title: text('[data-test-id^=ra-title-]'),
		clickTitle: clickable('[data-test-id^=ra-title-]'),
		location: text('[data-test-id^=ra-location-]'),
		status: text('[data-test-id^=ra-status-]'),
		acquisitionDate: text('[data-test-id^=ra-acquisition-date-]'),
		deleteAsset: clickable('.btn-delete-asset'),
	}),
	scrollAssetsInfinityLoaderInView: () => find('.infinity-loader').scrollIntoView(),
});

import { create, isVisible, fillable, clickable, collection, text } from 'ember-cli-page-object';
import { find } from '@ember/test-helpers';

export default create({
	isKnowMoreButtonVisible: isVisible('[data-test-id="know-more-button"]'),
	isAddNewButtonVisible: isVisible('[data-test-id="add-new-button"]'),
	clickAddNewButton: clickable('[data-test-id="add-new-button"]'),
	emptyObjects: {
		scope: '[data-test-id="no-data-container"]',
		isImgVisible: isVisible('[data-test-id="no-data-image"]'),
		noDataTitle: text('[data-test-id="no-data-title"]'),
		noDataDescription: text('[data-test-id="no-data-description"]'),
		isAddNewButtonVisible: isVisible('[data-test-id="no-data-add-new-button"]'),
	},
	boFormModal: {
		scope: '.business-object-modal',
		title: '[data-test-id="modal-title"]',
		fillTitle: fillable('[data-test-field-name="title"] input'),
		fillDescription: fillable('[data-test-field-name="description"] textarea'),
		titleErrorVisible: isVisible('[data-test-id="title-error"]'),
		submit: clickable('[data-test-id="modal-submit"]'),
	},
	businessObjectListTitle: text('[data-test-id="business-object-list-title"]'),
	businessObjectItems: collection('[data-test-id="business-object-list-item"]', {
		title: text('[data-test-id="item-title"]'),
		description: text('[data-test-id="item-description"]'),
	}),
	isDowngradeBannerVisible: isVisible('[data-test-id="downgrade-banner"]'),
	downgradeBannerText: text('[data-test-id="downgrade-banner"]'),
	scrollInfinityLoaderInView: () => find('.infinity-loader').scrollIntoView(),
});

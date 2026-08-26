import {
	create,
	isVisible,
	collection,
	clickable,
	property,
	text
} from 'ember-cli-page-object';

let selectors = {
	bannerTitle: '[data-test-id="cm-banner-title"]',
	bannerPrevBtn: '[data-test-id="pageNavPrev"]',
	bannerNxtBtn: '[data-test-id="pageNavNext"]',
	firstGalleryItem: '[data-test-id="cm-gallery-app-list"] .cm-gallery-item:first-child',
	galleryItem: '[data-test-id="cm-gallery-item"]',
	galleryAppListCont: '[data-test-id="cm-gallery-app-list"]',
	sidePane: '.ember-modal-dialog',
	installBtn: '[data-test-id="cm-app-install-btn"]'
};

export default create({
	// clickables
	bannerPrevBtn: clickable(selectors.bannerPrevBtn),
	bannerNxtBtn: clickable(selectors.bannerNxtBtn),
	installBtn: clickable(selectors.installBtn),
	// collections
	galleryAppListCont: collection(selectors.galleryAppListCont, {
		galleryItem: collection(selectors.galleryItem)
	}),
	// visibility
	isSidePaneVisible: isVisible(selectors.sidePane),
	// disabled
	bannerPrevBtnDisabled: property('disabled', selectors.bannerPrevBtn),
	bannerNxtBtnDisabled: property('disabled', selectors.bannerNxtBtn),
	// texts
	bannerTitle: text(selectors.bannerTitle)
});

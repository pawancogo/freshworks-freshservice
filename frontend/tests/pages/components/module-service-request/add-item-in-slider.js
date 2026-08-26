import { create, isVisible, count, clickable } from 'ember-cli-page-object';

const SELECTORS = {
  ADD_OR_ASS_SR_BTNS  : '[data-test-id="add-or-ass-child-sr-toggle"]',
  ITEM_CARD           : '.catalog-item-card',
  BUNDLE_ITEM_CARD    : '[data-test-id="item-345"]',
  WILL_CREATE_CHILD_ITEM_CARD    : '[data-test-id="item-13"]',
  ADOBE_CARD  : '[data-test-id="item-30"]',
  DETAIL_SECTION  : '[data-test-id="request-item-detail"]',
}

export default create({
  addSRChild: {
    toggleBtnsVisble        : isVisible(SELECTORS.ADD_OR_ASS_SR_BTNS)
  },
  addReqItem: {
    noOfServiceItemsListed  :	count(SELECTORS.ITEM_CARD),
    adobeCardClick          : clickable(SELECTORS.ADOBE_CARD),
  },
  bundleItemVisible  : isVisible(SELECTORS.BUNDLE_ITEM_CARD),
  createChildItemVisible  : isVisible(SELECTORS.WILL_CREATE_CHILD_ITEM_CARD),
  itemDetailVisible       : isVisible(SELECTORS.DETAIL_SECTION),
});

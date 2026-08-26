import { create, isPresent, count, collection, text, clickable } from 'ember-cli-page-object';


const PAGE_SELECTORS = {
  container: '[data-test-id="placeholder-container"]',
  toggleBtn: '.insert-placeholder-button',
  placeholderNavTabFirstChild: '[data-test-id="tab-placeholder"] a:nth-of-type(1) span.tab-title',
  placeholderNavTabSecondChild: '[data-test-id="tab-placeholder"] a:nth-of-type(2) span.tab-title',
  placeholderNavTab: '[data-test-id="tab-placeholder"] a',
  placeholderContentBtn: '[data-test-id="btn-placeholder"]',
  placeholderContentBtnFirstChild: '[data-test-id="btn-placeholder"]:nth-of-type(1)',
  placeholderModalCloseBtn: '[data-test-id="placeholder-select-close"]'
}

const placeholderPage = create({
  placeholderContainer: isPresent(PAGE_SELECTORS.container),
  placeholderToggleBtn: isPresent(PAGE_SELECTORS.toggleBtn),
  isFirstPlaceholderTabPresent: isPresent(PAGE_SELECTORS.placeholderNavTabFirstChild),

  placeholderTabsListCount: count(PAGE_SELECTORS.placeholderNavTab),
  placeholderBtnListCount: count(PAGE_SELECTORS.placeholderContentBtn),

  placeholderBtnList: collection(PAGE_SELECTORS.placeholderNavTab),

  placeholderToggleBtnContent: text(PAGE_SELECTORS.toggleBtn),
  placeholderFirstBtnContent: text(PAGE_SELECTORS.placeholderNavTabFirstChild),

  clickPlaceholderToggleBtn: clickable(PAGE_SELECTORS.toggleBtn),
  clickPlaceholderFirstContentBtn: clickable(PAGE_SELECTORS.placeholderContentBtnFirstChild),
  clickPlaceholderFirstNavTabBtn: clickable(PAGE_SELECTORS.placeholderNavTabFirstChild),
  clickPlaceholderSecondNavTabBtn: clickable(PAGE_SELECTORS.placeholderNavTabSecondChild),
  clickPlaceholderModalCloseBtn: clickable(PAGE_SELECTORS.placeholderModalCloseBtn),

});

export default placeholderPage;
import { create, triggerable, fillable, collection, hasClass, isVisible,
	 isHidden, text, count, visitable, clickable, attribute, value, contains } from 'ember-cli-page-object';

const SELECTORS = {
	EMPTY_STATE       : '.catalog-items-empty h2',
	EMPTY_STATE_TITLE : '.catalog-items-empty > h2',
	TITLE             : '#item-title-id',
	LAZY_LOADER       : '.infinity-loader .load-spinner',
	MAIN_CONTAINER    : '.main-container',
	FUL_EMPTY_STATE   : '.search-list-container .empty-states',
	CATEGORY          : {
		LINK                  : '#category-container a.category-item',
		FIRST                 : '#category-container a.category-item[data-list-index="0"]',
		CURRENT               : 'a.category-item[data-current]',
		ACTIVE                : 'a.category-item.active',
		HR_MANAGEMENT         : '[data-test-id="lnk-category-3"]',
		IT_SERVICE            : '[data-test-id="lnk-category-14"]',
		FACILITIES_MANAGEMENT : '[data-test-id="lnk-category-6"]'
	},
	SEARCH: {
		INPUT : '#search-catalog-items',
		CLEAR : '.search-input-wrapper .search-clear',
		TITLE : '#other-results',
		LIST  : '.list-catalog-items[data-test-id="other-results-list"]'
	},
	ITEM: {
		LIST    : '.list-catalog-items',
		LOADER  : '.list-catalog-items[data-test-id="list-dynamic-loader"]',
		CARD    : '.catalog-item-card',
		POPULAR : '[data-test-id="most-popular-list"]',
		NAME    : '.item-name',
		FIRST   : {
			NAME     : '[data-test-id="item-1"] .item-name',
			DELIVERY : '[data-test-id="item-1"] .delivery',
			COST     : '[data-test-id="item-1"] .cost',
			HYPHEN   : '[data-test-id="item-1"] .empty-hiphen'
		},
		SECOND  : {
			DELIVERY : '[data-test-id="item-2"] .delivery',
			COST     : '[data-test-id="item-2"] .cost',
		},
		THIRD  : {
			DELIVERY : '[data-test-id="item-3"] .delivery',
			COST     : '[data-test-id="item-3"] .cost',
			INFO     : '[data-test-id="item-3"] .item-attributes-info'
		}
	}
}

export default create({
	visitDefault                 : visitable('/catalog/request-items'),
	visitITServiceCategory       : visitable('/catalog/request-items?category=14'),
	visitAdobeSearch             : visitable('/catalog/request-items?search=Adobe'),
	visitITServiceEmployeeSearch : visitable('/catalog/request-items?category=14&search=Employee'),
	visitErrorCategory           : visitable('/catalog/request-items?category=404'),
	isFullEmptyStateVisible      : isVisible(SELECTORS.FUL_EMPTY_STATE),
	category: {
		count                     : count(SELECTORS.CATEGORY.LINK),
		firstCategoryText         : text(SELECTORS.CATEGORY.FIRST),
		activeText                : text(SELECTORS.CATEGORY.ACTIVE),
		title                     : text('#category-title'),
		mostPopularTitleVisible   : isVisible('#most-popular'),
		ariaCurrentCount          : count(SELECTORS.CATEGORY.CURRENT),
		ariaCurrentLinkText       : text(SELECTORS.CATEGORY.CURRENT),
		linkClickable             : clickable(SELECTORS.CATEGORY.HR_MANAGEMENT),
		isITServiceActive         : hasClass('active', SELECTORS.CATEGORY.IT_SERVICE),
		facilitiesManagementClick : clickable(SELECTORS.CATEGORY.FACILITIES_MANAGEMENT)
	},
	search: {
		textBoxVisible           : isVisible(SELECTORS.SEARCH.INPUT),
		value                    : value(SELECTORS.SEARCH.INPUT),
		clearBtnVisible          : isVisible(SELECTORS.SEARCH.CLEAR),
		clearBtnHidden           : isHidden(SELECTORS.SEARCH.CLEAR),
		clearBtnClickable        : clickable(SELECTORS.SEARCH.CLEAR),
		fillSearch               : fillable(SELECTORS.SEARCH.INPUT),
		keyUp                    : triggerable('keyup', SELECTORS.SEARCH.INPUT),
		otherResultsTitleVisible : isVisible(SELECTORS.SEARCH.TITLE),
		otherResultsListVisible  : isVisible(SELECTORS.SEARCH.LIST),
	},
	item: {
		count                : count(SELECTORS.ITEM.CARD),
		itemName             : text(SELECTORS.ITEM.FIRST.NAME),
		deliveryText1        : text(SELECTORS.ITEM.FIRST.DELIVERY),
		deliveryText2        : text(SELECTORS.ITEM.SECOND.DELIVERY),
		deliveryText3        : text(SELECTORS.ITEM.THIRD.DELIVERY),
		costText1            : text(SELECTORS.ITEM.FIRST.COST),
		cost2Hidden          : isHidden(SELECTORS.ITEM.SECOND.COST),
		cost3Hidden          : isHidden(SELECTORS.ITEM.THIRD.COST),
		emptyHyphenText1     : text(SELECTORS.ITEM.FIRST.HYPHEN),
		attributesText       : text(SELECTORS.ITEM.THIRD.INFO),
		isTitleIdAvailable   : contains(SELECTORS.TITLE),
		titleText            : text(SELECTORS.TITLE),
		listLabel            : attribute('aria-labelledby', SELECTORS.ITEM.LIST),
		emptyStateVisible    : isVisible(SELECTORS.EMPTY_STATE),
		emptyStateText       : text(SELECTORS.EMPTY_STATE),
		emptyStateTitleText  : text(SELECTORS.EMPTY_STATE_TITLE),
		mostPopularListCount : count(`${SELECTORS.ITEM.POPULAR} ${SELECTORS.ITEM.CARD}`),
		isLoaderVisible      : isVisible(SELECTORS.ITEM.LIST.LOADER),
		hasLabelInLoader     : attribute('aria-label', SELECTORS.ITEM.LIST.LOADER),
		lazyLoaderExist      : isVisible(SELECTORS.LAZY_LOADER),
		lazyLoaderRemoved    : isHidden(SELECTORS.LAZY_LOADER),
		scrollList           : triggerable('scroll', SELECTORS.MAIN_CONTAINER),
		list                 : collection(SELECTORS.ITEM.CARD, {
			                      name: text(SELECTORS.ITEM.NAME)
		                       }),
	}
});

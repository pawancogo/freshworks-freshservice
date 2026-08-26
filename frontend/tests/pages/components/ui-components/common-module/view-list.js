import {clickable, create, text, isPresent, count, collection, attribute, is} from "ember-cli-page-object";

// selectors
const sStarredListTitle = '[data-test-id="view-starred-title"]';

export default create({

		// clicks
		toggleMenu: clickable('.menu-trigger'),
		clickSecondUnstarredView: clickable('.view-unstarred li:nth-child(2) a'),
		clickUnstarredActiveItemStarBtn: clickable('.view-item.active .btn.star-view'),
		clickStarredActiveItemUnstarBtn: clickable('.view-item.active .btn.starred-view'),
		clickFocusBottomIndicator: clickable('.focus-indicator-bottom'),
		clickSearchInput: clickable('input#search-view-input'),

		// text
		menuTitle: text('.view-title'),
		viewsIndicatorText: text('.no-views'),
		unstarredListTitle: text('#view-unstarred'),
		starredListTitle: text(sStarredListTitle),
		activeItemText: text('li.view-item.active'),
		starredActiveItemText: text('.view-item.starred.active'),

		// checks
		isSearchPresent: isPresent('[data-test-id="search-bar"]'),
		isUnstarredListPresent: isPresent('.view-unstarred'),
		isStarredListPresent: isPresent('.view-starred'),
		isStarredListTitlePresent: isPresent(sStarredListTitle),
		isUnstarredActiveItemBtnPresent: isPresent('.view-item.active .btn.star-view'),
		isStarredActiveItemPresent: isPresent('.view-item.starred.active'),
		isUnstarBtnPresent: isPresent('.btn.starred-view'),

		// counts
		starredViewsCount: count('ul.view-starred .view-item'),
		unstarredViewsCount: count('ul.view-unstarred .view-item'),

		// isFocused
		isSearchInputFocused: is(':focus', '#search-view-input'),

		// collection
		unstarredViewFilters: collection('.view-unstarred .view-item', {
				id: attribute('data-test-allview-id')
		}),
		starredViewFilters: collection('.view-starred .view-item', {
				id: attribute('data-test-starredView-id')
		}),
});

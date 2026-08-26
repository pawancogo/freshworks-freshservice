import { clickable, create, isVisible, visitable, hasClass } from 'ember-cli-page-object';

const selectors = {
	viewList: {
		trigger: '#header-page-title-container button.module-view-list-trigger',
		default: {
			allChanges: '#header-page-title-container .menu-list-container li.default-view[data-test-allview-id="all"] a'
		},
		sortDropdown: '[data-test-id="table-sort-default-dropdown"] svg'
	}
}

export default create({
	navigatedToDetailsPage: isVisible('.change-shimmer-loader-container'),

	visitPage: visitable('/changes'),
	visitPageWithFilter: visitable('/changes/view/:view_id'),
	visitPageWithUnassignedFilterAndDefaultQuery0: visitable('/changes/view/unassigned?default_query=0'),
	visitPageWithAllFilterAndDefaultQuery1: visitable('/changes/view/all?default_query=1&query_hash=%5B%7B"value"%3A"4"%2C"condition"%3A"priority"%2C"type"%3A"default"%2C"operator"%3A"is"%7D%5D'),

	openChangeCalender: clickable('[data-test-id="view-change-calender-btn"]'),
	openExploreChangeManagement: clickable('[data-test-id="explore-change-management-btn"]'),

	urls: {
		myOpen: '/changes/view/my_open',
		all: '/changes/view/all',
		deleted: '/changes/view/deleted',
		unassigned: '/changes/view/unassigned'
	},

	viewList: {
		clickTrigger: clickable(selectors.viewList.trigger),
		default: {
			clickAllChanges: clickable(selectors.viewList.default.allChanges),
		},
		sortDropdownDisabled: hasClass('disabled', selectors.viewList.sortDropdown),
		moveWorkspace: clickable('[data-test-id="move-change-workspace-btn"]')
	}

});

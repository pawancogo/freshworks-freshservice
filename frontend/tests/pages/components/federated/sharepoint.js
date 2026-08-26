import {
	create, isVisible, property, clickable, is, collection, fillable, triggerable
} from 'ember-cli-page-object';

const SELECTORS = {
	'MAIN_CONTENT': '[data-test-id="main-content"]',
	'SIDEBAR_CONTENT': '[data-test-id="sidebar-content"]',
	'BACK_BUTTON': '[data-test-id="back-btn"]',
	'SETTINGS_PAGE': '[data-test-id="panel_settings"]',
	'SETTINGS_PAGE_LOADER': '[data-test-id="settings-page-loader"]',
	'CONFIG_PAGE': '[data-test-id="config-page"]',
	'SYNC_STATUS_PAGE': '[data-test-id="sync-status-page"]',
	'CANCEL_BTN': '[data-test-id="cancel-btn"]',
	'EDIT_BTN': '[data-test-id="edit-btn"]',
	'SAVE_BTN': '[data-test-id="save-btn"]',
	'STATIC_ENABLED_STATE': '[data-test-id="static-enabled-state"]',
	'TOGGLE_STATE': '[data-test-checkbox]',
	'SUB_CONFIG': '[data-test-id="sub-config"]',
	'ADDITIONAL_CONFIG': '[data-test-id="additional-config"]',
	'BETA_TAG': '[data-test-id="beta-tag"]',
	'SELECTED_SITES_LOADER': '[data-test-id="selected-sites-loader"]',
	'SELECTED_SITES_LIST': '[data-test-id="selected-sites-list"]',
	'SELECTED_SITES_CONTAINER': '[data-test-id="selected-sites-container"]',
	'INLINE_ERROR': '.inline-messages-error',
	'PRIMARY_STATUS_BADGE': '[data-test-id="status-badge"]',
	'CONFIGS_SITES_LOADER': '[data-test-id="config-sites-loader"]',
	'EMPTY_STATE': '.empty-state',
	'SITES_EXCEEDED_ERROR': '[data-test-id="sites-exceeded-error-msg"]',
	'SITES_TO_SYNC': '[data-test-id="sites-to-sync-container"]',
	'SELECT_ALL_SITES': '#sharepoint-select-all-sites',
	'SITES_CHECKBOX': '.sites-list-main input[type="checkbox"]',
	'DEBOUNCED_SEARCH': '[data-test-id="debounced-search-input"]',
	'CLEAR_SEARCH_BTN': '[data-test-id="clear-search"]',
	'SITES_NEARING_INFO': '[data-test-id="sites-nearing-info"]',
	'CLOSE_INFO_BTN': '[data-test-id="close-banner-button"]',
	'SHOW_MORE_SITES_BTN': '[data-test-id="show-more-sites-btn"]',
	'SITES_BADGE': '.sites-badge',
	'LOGS_TAB': '[data-test-id="logs-tab"]',
	'EMBER_TABLE_ROW': '#ember-table-component tbody .et-tr',
	'VIEW_DETAILS_BTN': '[data-test-id="view-details-btn"]',
	'SYNC_STATUS_COLUMN': '[data-name="status"] .ember-badge',
}

export default create({
	mainContent:{
		scope: SELECTORS.MAIN_CONTENT,
		isVisible: isVisible(),
		isBackBtnVisible: isVisible(SELECTORS.BACK_BUTTON),
	},
	sidebarContent:{
		scope: SELECTORS.SIDEBAR_CONTENT,
		isVisible: isVisible()
	},
	isSettingsLoaderVisible:{
		scope: SELECTORS.SETTINGS_PAGE_LOADER,
		isVisible: isVisible(),
	},
	configPage:{
		scope: SELECTORS.CONFIG_PAGE,
		isVisible: isVisible(),
		cancelBtn: {
			scope: SELECTORS.CANCEL_BTN,
			isVisible: isVisible(),
			click: clickable()
		},
		saveBtn: {
			scope: SELECTORS.SAVE_BTN,
			isVisible: isVisible(),
			disabled: property('disabled'),
			click: clickable()
		},
		isSitesLoaderVisible: isVisible(SELECTORS.CONFIGS_SITES_LOADER),
		isEmptyStateVisible: isVisible(SELECTORS.EMPTY_STATE),
		sitesExceededError:{
			scope: SELECTORS.SITES_EXCEEDED_ERROR,
			isVisible: isVisible(),
			isFocussed: is(':focus')
		}
	},
	syncStatusPage:{
		scope: SELECTORS.SYNC_STATUS_PAGE,
		isVisible: isVisible(),
		isPrimaryStatusBadgeVisible: isVisible(SELECTORS.PRIMARY_STATUS_BADGE),
		editBtn:{
			scope: SELECTORS.EDIT_BTN,
			isVisible: isVisible(),
			click: clickable()
		},
		isInlineErrorVisible: isVisible(SELECTORS.INLINE_ERROR),
		isSitesContainerVisible: isVisible(SELECTORS.SELECTED_SITES_CONTAINER),
		isSitesLoaderVisible: isVisible(SELECTORS.SELECTED_SITES_LOADER),
		sitesList:{
			isVisible: isVisible(SELECTORS.SELECTED_SITES_LIST)
		}
	},
	sitesToSync:{
		scope: SELECTORS.SITES_TO_SYNC,
		isVisible: isVisible(),
		selectAllSites: {
			scope: SELECTORS.SELECT_ALL_SITES,
			click: clickable()
		},
		sitesCheckboxes: collection(SELECTORS.SITES_CHECKBOX, {
			isVisible: isVisible(),
			isChecked: property('checked'),
			click: clickable()
		}),
		searchInput:{
			scope: SELECTORS.DEBOUNCED_SEARCH,
			fill: fillable(),
			triggerKeyUp: triggerable('keyup')
		},
		clearSearchBtn:{
			scope: SELECTORS.CLEAR_SEARCH_BTN,
			isVisible: isVisible(),
			click: clickable()
		},
		sitesNearingInfo:{
			scope: SELECTORS.SITES_NEARING_INFO,
			isVisible: isVisible(),
			closeBtn:{
				scope: SELECTORS.CLOSE_INFO_BTN,
				click: clickable()
			}
		}
	},
	selectedSitesList:{
		scope: SELECTORS.SELECTED_SITES_LIST,
		isVisible: isVisible(),
		showMoreSitesBtn:{
			scope: SELECTORS.SHOW_MORE_SITES_BTN,
			isVisible: isVisible(),
			click: clickable()
		},
		sitePills: collection(SELECTORS.SITES_BADGE, {
			isVisible: isVisible()
		})
	},
	logsTab: {
		scope: SELECTORS.LOGS_TAB,
		isVisible: isVisible(),
		isEmptyStateVisible: isVisible(SELECTORS.EMPTY_STATE),
		tableRows: collection(SELECTORS.EMBER_TABLE_ROW, {
			viewDetailsButton: {
				scope: SELECTORS.VIEW_DETAILS_BTN,
				isVisible: isVisible(),
				click: clickable(),
				disabled: property('disabled')
			},
			syncStatusBadge: {
				scope: SELECTORS.SYNC_STATUS_COLUMN
			}
		})
	}
});

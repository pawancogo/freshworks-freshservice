const RESPONSIVE_TAB_NAV_CONFIG = {
	tab_text_font: '600 14px -apple-system, BlinkMacSystemFont, "Segoe UI", "Roboto", "Helvetica Neue", Arial, sans-serif',
	tab_pill_font: '400 12px -apple-system, BlinkMacSystemFont, "Segoe UI", "Roboto", "Helvetica Neue", Arial, sans-serif',
	offset: 18,
	tab_padding_width: 32,
	tab_pill_width: 24,
	more_tab_width: 84
}

const DEFAULT_TABS = [{ name: 'details' }];

const DETAILS_TAB_COMPONENTS = (moduleName) => {
	const baseTabs = {
		notes: 'ui-components/common-module/tabs/notes',
		tasks: 'ui-components/common-module/tabs/tasks',
		assets: 'ui-components/common-module/tabs/assets',
		inventory_and_services: 'ui-components/common-module/tabs/ci-services',
		associations: 'ui-components/common-module/tabs/associations',
		activity: 'ui-components/common-module/tabs/activities' 
	}

	const baseConfig = {
		problem: {
			...baseTabs,
			details: 'module-problems/details/tabs/details'
		},
		change: {
			...baseTabs,
			details: 'module-changes/details/tabs/details',
			devops: 'module-changes/details/tabs/devops',
			risk: 'module-changes/details/tabs/risk',
			impacted_services: 'ui-components/common-module/tabs/impacted-services',
			approvals:	'ui-components/common-module/tabs/approvals'
    },
		release: {
			...baseTabs,
			details: 'module-releases/details/tabs/details',
		}
	}

	return baseConfig[moduleName];
};

// To perform a given tab content's component creation in bg without visual activation of that tab
// Useful for any data manipulation on the tab, even when tab is not yet created/activated (ex: BR on planning fields in Change details page)
const BG_LOADABLE_TABS = {
	'ticket': ['resolution_notes'],
	'problem': [],
	'change': ['details'],
	'release': []
};

export {
	RESPONSIVE_TAB_NAV_CONFIG,
	DEFAULT_TABS,
	DETAILS_TAB_COMPONENTS,
	BG_LOADABLE_TABS
}

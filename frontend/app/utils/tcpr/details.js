import { hookDynamicBannerBasedCalc } from "../common";
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

import { openUrl } from 'freshservice/utils/common';

const bannerListener = ({
	pageSidebarParent = document.querySelector('.tcpr-details-sidebar'),
	pageTitleElement = document.querySelector('.tcpr-show-page .problem-summary-and-actions'),
	pageSidebarWidgetPanelEl = document.querySelector('.tcpr-details-sidebar > .tcpr-widgets'),
	pageSidebarWidgetIconsPaneEl = document.querySelector('.tcpr-details-sidebar > .tcpr-widgets-icon')
} = {}) => {

	// Sidebar parent wrapper
	hookDynamicBannerBasedCalc([{
		el: pageSidebarParent,
		setElmCustomProperty: 'height'
	}]);

	// Widgets sidebar panel
	hookDynamicBannerBasedCalc([{
		el: pageSidebarWidgetPanelEl,
		skipHeaderHeight: true,
		stickyElemQuery: '.sticky-element--sticky .tcpr-tabs',
		dependencies: [{ el: pageTitleElement }],
	}]);

	// Widgets icon panel
	hookDynamicBannerBasedCalc([{
		el: pageSidebarWidgetIconsPaneEl,
		skipHeaderHeight: true,
		stickyElemQuery: '.sticky-element--sticky .tcpr-tabs',
		dependencies: [{ el: pageTitleElement }],
	}]);
};

const minSupportedScreenBreakpoint = [1024, 1154] // [minWidth, maxWidth] in px

const stickyStateHandler = (state, supportTabsFullWidth = false) => {
	const dynamicBannerElement = document.querySelector('.dynamic-banner-container.has-content');
	const holidayThemeBannerElement = document.querySelector('.fs-theme-banner.inner-banner:not(.hide)');
	const pageTitleElement = document.querySelector('.tcpr-show-page .quick-actions-bar');
	const tcprStickyTab = document.querySelector('.tcpr-show-page .sticky-element--sticky .tcpr-tabs');
	const cabMeeting = document.querySelector('.cab-meeting-wrapper');

	const pageBannerHeight = (dynamicBannerElement?.offsetHeight || 0) + (holidayThemeBannerElement?.offsetHeight || 0);
	const pageTitleHeight = pageTitleElement?.offsetHeight || 0;
	const cabMeetingHeight = 60;

	// on small screen tabs will be 100% width, so adjusting sidebar top with that.
	let tabHeightOnSmallScreen = 0;
	if (tcprStickyTab && supportTabsFullWidth) {
		const [minWidth, maxWidth] = minSupportedScreenBreakpoint;
		const smallScreen = window.innerWidth >= minWidth && window.innerWidth <= maxWidth;
		tabHeightOnSmallScreen = smallScreen ? tcprStickyTab?.offsetHeight : 0;
	}
	
	// 1. Widgets accordion pane calculation
	let widgetsSidebarEl = document.querySelector('.tcpr-details-sidebar > #widgets-sidebar');
	let widgetsPanelTop;

	let widgetsPanelHeightVal = pageTitleHeight + tabHeightOnSmallScreen;
	state?.isSticky && (widgetsPanelHeightVal = widgetsPanelHeightVal - pageBannerHeight);
	widgetsPanelTop = widgetsPanelHeightVal;

	if(cabMeeting) {
		widgetsPanelHeightVal += cabMeetingHeight;
	}

	Object.assign(widgetsSidebarEl.style, {
		top: `${widgetsPanelTop}px`,
		height: `calc(100% - ${widgetsPanelHeightVal}px)`
	});

	// 2. Widget icons pane calculation
	let widgetIconsPaneEl = document.querySelector('.tcpr-details-sidebar > .tcpr-widgets-icon');

	let pageSidebarTop = pageTitleHeight + tabHeightOnSmallScreen;
	if (state?.isSticky && pageBannerHeight) {
		pageSidebarTop = pageSidebarTop - pageBannerHeight;
	}

	const widgetIconsPanelHeight = `calc(100% - ${pageSidebarTop}px)`;
	Object.assign(widgetIconsPaneEl.style, { top: `${pageSidebarTop}px`, height: widgetIconsPanelHeight });
};

const _redirectToListView = ({ module, transition, flashMessages, msg }) => {
		transition.abort();
		flashMessages.danger(msg);
		openUrl(module);
}

const handleRouteFailure = (errorResponse, transition, { module, flashMessages, intl, currentUser, router }) => {
	if (errorResponse) {
		const errStatus = +errorResponse.errors?.[0]?.status;
		const errors = [HTTP_STATUS_CODES.Unauthorized, HTTP_STATUS_CODES.Forbidden];

		if (errStatus === HTTP_STATUS_CODES.InternalServerError) {
			flashMessages.danger(intl.t('fs.errors.something_went_wrong'));
		} else if(errors.includes(errStatus)) {
			_redirectToListView({ router, module, transition, flashMessages, currentUser, msg: intl.t('fs.errors.not_allowed') });
		} else {
			_redirectToListView({ router, module, transition, flashMessages, currentUser, msg: intl.t('fs.errors.generic_error') });
		}
	}
}

export {
	bannerListener,
	handleRouteFailure,
	stickyStateHandler
}

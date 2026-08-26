import { getStatusPageDomainSuffix } from "freshservice/utils/status-page/create";
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import { BREADCRUMB_CONFIGS } from 'freshservice/constants/admin/status-page/breadcrumbs';
import moment from 'moment';

function createSelectAllRecord($store, attrs) {
	let selectAllRecord = $store.peekRecord('status-service', '-1');
	if (!selectAllRecord) {
		$store.createRecord('status-service', { id: -1, name: 'Select All', ...attrs });
	}
}

function clearSelectAllRecord($store) {
	const selectAllRecord = $store.peekRecord('status-service', '-1');
	if (selectAllRecord) {
		selectAllRecord.unloadRecord();
	}
}

function formatTime(time) {
	return time ? moment(time).format('MMM D, h:mm A') : '';
}

function formatMaintenanceWindowTime(time) {
	return time ? moment(time).format('MMM D, YYYY, h:mm A') : '';
}

function getStatusPageUrl(statusPage, currentAccount, isPublicUrl) {
	if(statusPage?.customDomain && (isPublicUrl || statusPage.settings?.custom_domain_settings.ssl_state === 'active')) {
		return `https://${statusPage.customDomain}`;
	}
	return `https://${statusPage?.domain}.${getStatusPageDomainSuffix(currentAccount.full_domain)}`;
}

function showErrorMessages(err) {
	let errorMessage = this.intl.t('fs.errors.something_went_wrong');
	const errors = err.errors;
	if(errors?.length) {
		const messagesList = [];
		errors.forEach((error) => {
			const validationError = error.detail;
			if(validationError) {
				const { field, code } = validationError;
				if(code === 'invalid' || code === 'invalid_phone_number') {
					errorMessage = this.intl.t('fs.errors.invalid_field', { field });
				} else if(code === 'reply_email_verification_link_already_sent') {
					errorMessage = this.intl.t('fs.status_page.customization.email.reply_to_email.verification_link_shared');
				} else if(field === 'reply_email.draft_email' && code === 'not_found') {
					errorMessage = this.intl.t('fs.status_page.customization.email.reply_to_email.email_unverified');
				} else if (code === 'duplicate name') {
					errorMessage = this.intl.t(`fs.status_page.errors.duplicate_status`);
				} else {
					const errorKey = `fs.status_page.errors.${field}.${code}`;
					errorMessage = this.intl.exists(errorKey) ? this.intl.t(errorKey) : this.intl.t('fs.errors.something_went_wrong');
				}
				messagesList.push({ text: errorMessage});
			}
		});
		this.flashMessages.danger(null, { messages: messagesList });
	} else {
		this.flashMessages.danger(errorMessage);
	}
}

/**
 * Helper function to extract status_page_id from router by traversing parent routes.
 * The status_page_id param is defined on the 'admin.status-pages.show' parent route,
 * so child routes need to traverse up the route hierarchy to find it.
 *
 * @param {Object} router - The router service
 * @returns {string|null} The status page ID or null if not found
 * @private
 */
function getStatusPageIdFromRoute(router) {
	let statusPageId = router.currentRoute?.params?.status_page_id;

	// If not found in current route, check parent route params
	if (!statusPageId && router.currentRoute?.parent) {
		let route = router.currentRoute.parent;
		while (route && !statusPageId) {
			statusPageId = route.params?.status_page_id;
			route = route.parent;
		}
	}

	return statusPageId;
}

/**
 * Get the current status page model from the store by ID from route params.
 *
 * @param {Object} store - The Ember Data store service
 * @param {Object} router - The router service
 * @returns {Object|null} The status page model or null if not found
 */
function getCurrentStatusPage(store, router) {
	const statusPageId = getStatusPageIdFromRoute(router);

	if (statusPageId) {
		return store.peekRecord('status-page', statusPageId);
	}
	return null;
}

/**
 * Smart transition helper for status page routes that automatically handles status_page_id parameter.
 *
 * @param {Object} router - The router service
 * @param {string} targetRoute - The target route name
 * @param {Object} options - Optional configuration
 * @param {string|number} options.statusPageId - Explicit status page ID (required for CREATE flow)
 * @returns {Promise} The transition promise
 */
function transitionToStatusPageRoute(router, targetRoute, options = {}) {
	const { statusPageId } = options;

	if (targetRoute.includes('admin.status-pages.show')) {
		const routeStatusPageId = statusPageId || getStatusPageIdFromRoute(router);

		if (!routeStatusPageId) {
			console.error('Status page ID is required for status-pages routes');
			return router.transitionTo(targetRoute);
		}

		return router.transitionTo(targetRoute, routeStatusPageId);
	}

	return router.transitionTo(targetRoute);
}

/**
 * Return tab settings for the current multi-status-page context.
 * The currentRouteName parameter is kept for backward compatibility.
 *
/**
 * Build breadcrumbs from configuration for status page components.
 *
 * @param {string} pageKey - Key from BREADCRUMB_CONFIGS (e.g., 'CUSTOMIZATION', 'MANAGE')
 * @param {string} currentRouteName - Current route name from router (kept for backward compat)
 * @param {Object} intl - Intl service for translations
 * @param {Object} options - Additional options
 * @param {string} options.dynamicTitle - For dynamic titles (subscriber forms, embed details)
 * @returns {Array} Array of breadcrumb objects
 */
function buildStatusPageBreadcrumbs(
	pageKey,
	currentRouteName,
	intl,
	options = {}
) {
	// Pull the required page configuration
	const crumbConfig = BREADCRUMB_CONFIGS[pageKey];

	return crumbConfig.map((crumb) => {
		// Handle dynamic title (for subscriber form, embed details, etc.)
		if (crumb.isDynamic) {
			return {
				title: options.dynamicTitle || '',
				testId: `${pageKey.toLowerCase()}-dynamic-title`,
				...(crumb.isLast && {
					isLast: true,
				}),
			};
		}
		// Handle static breadcrumbs
		const breadcrumb = {
			title: intl.t(crumb.titleKey),
			testId: `status-page-${crumb.routeKey?.toLowerCase() || 'title'}`,
		};

		if (!crumb.isLast && crumb.routeKey) {
			const routeKey = crumb.routeKey;
			const actualRoute = STATUS_PAGES_ROUTES[routeKey];
			const workspaceId = options.workspaceId;
			const statusPageId = options.statusPageId;

			if (actualRoute) {
				if (
					(actualRoute === 'admin.status-pages.index' ||
						actualRoute === 'admin.status-pages') &&
					workspaceId
				) {
					const routeIndex = `/b/ws/${workspaceId}/admin/status-pages`;
					breadcrumb.reactPjax = {
						transitionTo: JSON.stringify({ name: routeIndex }),
						models: [],
						href: routeIndex,
					};
				} else {
					breadcrumb.linkToPjax = {
						transitionTo: {
							name: actualRoute,
							models: actualRoute.includes('admin.status-pages.show')
								? [statusPageId]
								: [],
						},
					};
				}
			}
		}
		return breadcrumb;
	});
}

export {
	createSelectAllRecord,
	clearSelectAllRecord,
	getStatusPageUrl,
	formatTime,
	formatMaintenanceWindowTime,
	showErrorMessages,
	buildStatusPageBreadcrumbs,
	transitionToStatusPageRoute,
	getCurrentStatusPage,
	getStatusPageIdFromRoute
}

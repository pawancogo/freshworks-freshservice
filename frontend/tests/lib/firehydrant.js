import {
	FIREHYDRANT_MARKETPLACE_APP_ID,
	FIREHYDRANT_MARKETPLACE_APP_NAME,
} from 'freshservice/constants/tickets/firehydrant';

const WORKDAY_CONNECTOR_APP_STUB = { displayName: 'Workday Connector', id: 448911 };

/** Returns a FireHydrant marketplace app record for tests. */
export function getFireHydrantApp(overrides = {}) {
	return {
		id: FIREHYDRANT_MARKETPLACE_APP_ID,
		displayName: FIREHYDRANT_MARKETPLACE_APP_NAME,
		activated: false,
		element: document.createElement('div'),
		trigger() {},
		parentWidgetId: {},
		...overrides,
	};
}

/**
 * Returns a minimal marketplace app object for tests. `overrides` replace or extend the defaults.
 * @param {Record<string, unknown>} [overrides]
 */
export function buildMarketplaceSidebarAppStub(overrides = {}) {
	return {
		trigger() {},
		element: { addEventListener() {}, removeEventListener() {} },
		activated: false,
		parentWidgetId: {},
		appInstance: { workspaceId: null },
		...overrides,
	};
}

/**
 * Returns a promise that resolves to an array of marketplace app stubs for the given options.
 * @param {object} options
 * @param {boolean | 'wrong-display-name'} [options.includeFireHydrantApp]
 * @param {boolean} [options.includeOther]
 */
export function resolveMarketplaceSidebarAppsListForStub({
	includeFireHydrantApp,
	includeOther = true,
}) {
	const apps = [];
	if (includeOther) {
		apps.push(buildMarketplaceSidebarAppStub(WORKDAY_CONNECTOR_APP_STUB));
	}
	if (includeFireHydrantApp === true) {
		apps.push(getFireHydrantApp());
	} else if (includeFireHydrantApp === 'wrong-display-name') {
		apps.push(buildMarketplaceSidebarAppStub({ displayName: 'NotFireHydrant', id: 999999 }));
	}
	return Promise.resolve(apps);
}

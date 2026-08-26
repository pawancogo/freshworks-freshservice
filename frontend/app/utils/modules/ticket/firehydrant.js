import ENV from 'freshservice/config/environment';
import {
	FIREHYDRANT_MARKETPLACE_APP_ID,
	FIREHYDRANT_MARKETPLACE_APP_NAME,
} from 'freshservice/constants/tickets/firehydrant';

/**
 * Checks if the passed app is the FireHydrant marketplace app.
 *
 * @param {{ id?: string|number, displayName?: string }} app
 * @returns {boolean}
 */
export function isFireHydrantMarketplaceApp(app) {
	if (!app) {
		return false;
	}
	if (ENV.buildEnvironment === 'production') {
		return Number(app.id) === FIREHYDRANT_MARKETPLACE_APP_ID;
	}
	return app.displayName === FIREHYDRANT_MARKETPLACE_APP_NAME;
}

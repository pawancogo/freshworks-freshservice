import ENV from 'freshservice/config/environment';

/** Marketplace app display name for the FireHydrant integration. */
export const FIREHYDRANT_MARKETPLACE_APP_NAME = 'FireHydrant';

/** Marketplace app id for the FireHydrant integration. */
export const FIREHYDRANT_MARKETPLACE_APP_ID = 393698;

/** Milliseconds to wait before clearing a stuck FireHydrant loading state when the marketplace app list never finishes. */
export const FIREHYDRANT_APP_LOADING_FALLBACK_MS =
	ENV.environment === 'test' ? 5000 : 30000;

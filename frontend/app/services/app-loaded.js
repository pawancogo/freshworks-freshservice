/* eslint-disable no-console */
import Service from '@ember/service';
import { APP_READY_EVENT } from 'freshservice/constants/app-constants';
/**
 *
 * @class AppLoadedService
 * @extends Service
 * @description
 * 'frontend-app-loaded' is a special event that is being raised once the ember app is ready (by the InteractivityBeacon component in any given ember page).
 * This is currently being used to load deferred legacy assets, on the legacy side.
 *
 * This service reuses the same event to trigger/execute any deferrable post-app-ready api flows when added appropriately.
 * Ex: New ticket page - for delayed loading of marketplace apps after app is ready
 */
export default class AppLoadedService extends Service {

	/**
	 * @method addHandler
	 * @public
	 * @description Adds the given handler to the app-ready event, and auto-unhooks the handler in the callback.
	 * @param {Function} handler
	 * @param {Boolean} once, defaults to false
	 */
	addHandler(handler, once = false) {
		if (handler) {
			console.log(`LOG: [AppLoadedService] :: handler for '${APP_READY_EVENT}' event hooked ${once ? 'once ' : ''} and ready`);

			let callback = () => {
				handler();
				this._removeHandler(callback);
			};

			window.addEventListener(APP_READY_EVENT, callback, { once });
		}
	}

	/**
	 * @method removeHandler
	 * @description Removes the given handler for the app-ready event
	 * @param {Function} handler
	 */
	_removeHandler(handler) {
		if (handler) {
			console.log(`LOG: [AppLoadedService] :: handler for '${APP_READY_EVENT}' event unhooked and discarded`);
			window.removeEventListener(APP_READY_EVENT, handler);
		}
	}
}

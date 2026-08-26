import { getOwner } from '@ember/application';
import Service, { inject as service } from '@ember/service';
import { run } from '@ember/runloop';
import { pluralize } from 'ember-inflector';

import { RTS_SUPPORTED_MODULES } from 'freshservice/constants/tcpr/details/auto-refresh';
/**
 * @class EagerRtsDetailsNavService
 *
 * @description
 * - This service class is used to eagerly set-up RTS connection for an upcoming module-details page transition.
 * - To be used preferably in new-module page (ex: new ticket page, new SR, etc)
 * - Acts as an abstraction layer on top of `services/sockets/{module}-details-rts.js`
 *
 * Q: Why eager-init the RTS ??
 * A: Having the RTS init step in the new-module page will save the corresponding time in the module-details page,
 *    thereby allowing any early page events like workflow events, to be shown as auto-refresh notifications and not missing them out,
 * 		as RTS init takes ~1-2s by itself
 *
 * @example
 *  - To optimize RTS load times in Ticket Details page, we will use this class in New Ticket / New SR pages.
 *
 * @expects
 *  - Expects a module-level RTS handler file present inside `services/sockets` folder for the lookup (Ex: `services/sockets/ticket-details-rts.js`)
 * 	- Module details route to be `<module_name_in_plural>.show` (Ex: tickets.show.index)
 * 	- `initializeRTSConnection()` & `closeRTSConnection()` to be present in `service/sockets/${module}-details-rts`
 *
 * @method init(module)
 * 	- Invoking this method will eager-initialize the RTS connection for the module-details page
 *  - Calls `initializeRTSConnection()` method on the `service:sockets.${module}-details-rts`
 *  - To be invoked preferably after form load step.
 *
 * @method destroy(module)
 *  - Invoking this method will close the above created RTS connection.
 *  - When called, will check if the current route is not module-details page and calls `closeRTSConnection()`
 * method on the `service:sockets.${module}-details-rts`
 *  - To be invoked preferable in `willDestroy()` hook
 */
export default class EagerRtsDetailsNavService extends Service {
	@service router;

	getModDetailsRtsService(module) {
		if(RTS_SUPPORTED_MODULES.includes(module)) {
			return getOwner(this).lookup(`service:sockets.tcpr-details-rts-setup`);
		}

		return getOwner(this).lookup(`service:sockets.${module}-details-rts`);
	}

	isTargetRoute(targetRoute) {
		return this.router.currentRouteName?.includes(targetRoute);
	}

	targetDetailsRoute(module) {
		return `${pluralize(module)}.show`;
	}

	/**
	 * Eager-prepare RTS connection for module details for forward navigation (NEW MODULE PAGE --> MODULE DETAILS PAGE)
	 *
	 * @public
	 * @method initialize
	 * @param {String} module - singular module name (ex: ticket)
	 */
	initialize(module) {
		if (!module) {
			/* eslint-disable no-console */
			console.warn(`Missing mandatory param - 'module' for EagerRtsDetailsNavService.init()`);
			return;
		}

		const modDetailsRtsService = this.getModDetailsRtsService(module);

		run.next(() => modDetailsRtsService?.initializeRTSConnection(null, {moduleName: module})); // Sets channel name as '*' to fetch RTS token from BE
	}

	/**
	 * Close details-page RTS socket when the next page is not exactly module.show (ember) (NEW MODULE PAGE --> NON MODULE-DETAILS PAGE / ANY PAGE *)
	 *
	 * @public
	 * @method routeBasedDestroy
	 * @param {String} module - singular module name (ex: ticket)
	 */
	routeBasedDestroy(module) {
		if (!module) {
			/* eslint-disable no-console */
			console.warn(`Missing mandatory param - 'module' for EagerRtsDetailsNavService.destroy()`);
			return;
		}

		const modDetailsRtsService = this.getModDetailsRtsService(module);
		const hasDetailsRts = modDetailsRtsService?.isInited;
		const detailsRoute = this.targetDetailsRoute(module);
		const isDetailsTargetRoute = this.isTargetRoute(detailsRoute);

		if (!hasDetailsRts || isDetailsTargetRoute) {
			return;
		}

		run.next(() => modDetailsRtsService?.closeRTSConnection(true));
	}
}

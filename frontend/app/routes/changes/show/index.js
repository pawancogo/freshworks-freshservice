import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { getOwner } from '@ember/application';

/**
 * @public
 * @class ChangesShowRoute
 * @description
 *  - Change show page route specific related logics
 */
export default class ChangesShowIndexRoute extends Route {

	@service('sockets.tcpr-details-rts-setup') rtsSetup;

	beforeModel(transition) {
		let changeId = transition.to?.parent?.params['change_id'];
		this.subscribeChannelsIfPending(changeId);
	}

	refresh() {
		getOwner(this).lookup("route:changes.show").refresh();
	}

	/* Prep RTS subscription for details page (reuse instance if already inited from new change page) */
	subscribeChannelsIfPending(changeId) {
		if(changeId && this.rtsSetup.socketActionsRts) {
			let { isIniting, areChannelsSubscribed } = this.rtsSetup.socketActionsRts;
			// Instance existing, but no subscriptions
			if(isIniting && !areChannelsSubscribed) {
				this.rtsSetup.reUseRTS(changeId);
			}
		}
	}

	resetController(controller, isExiting) {
		if (isExiting) {
			// as queryParams is sticky in ember, on leave route resetting queryParams
			controller.set('current_tab', null);
			controller.set('source_page', null);
			controller.set('meeting_id', null);
			controller.set('topic', null);
		}
	}
}

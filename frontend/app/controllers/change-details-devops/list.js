import Controller from '@ember/controller';
import { action } from "@ember/object";
import { inject as service } from "@ember/service";
import { IFRAME_CHANNEL_LIST, IFRAME_EVENTS } from "freshservice/constants/iframe";
import { tracked } from "@glimmer/tracking";

export default class ChangeDetailsDevopsListController extends Controller {
	@tracked showActionBtn = false;
	@tracked showComponent = false;

	@service iframe;

	constructor() {
		super(...arguments);
		this.iframe.registerIframeEvent(IFRAME_CHANNEL_LIST.DEVOPS_LIST, {
			[IFRAME_EVENTS.ENABLE_ACTIONS]: this.enableActions,
			[IFRAME_EVENTS.SHOW_COMPONENT]: this.setShowComponent
		});
		this.iframe.triggerEvent([IFRAME_EVENTS.COMPONENT_LOADED]);
	}

	@action
	setShowComponent() {
		this.showComponent = true;
	}

	@action
	enableActions() {
		this.showActionBtn = true;
	}

	@action
	openModalInIframe(mode, entityType) {
		this.iframe.triggerEvent([IFRAME_EVENTS.OPEN], { mode, entityType });
	}

	@action
	showToasterMsg(msg, type) {
		this.iframe.triggerEvent([IFRAME_EVENTS.TOASTER_MSG], {
			msg,
			type
		});
	}

}

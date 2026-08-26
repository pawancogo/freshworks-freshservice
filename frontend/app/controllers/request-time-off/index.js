import Controller from '@ember/controller';
import { action } from "@ember/object";
import { inject as service } from "@ember/service";
import { IFRAME_CHANNEL_LIST, IFRAME_EVENTS } from "freshservice/constants/iframe";
import { tracked } from "@glimmer/tracking";

export default class RequestTimeOffController extends Controller {
	@tracked showComponent;

	@service iframe;

	constructor() {
		super(...arguments);
		this.iframe.registerIframeEvent(IFRAME_CHANNEL_LIST.REQUEST_TIME_OFF, {
			[IFRAME_EVENTS.SHOW_COMPONENT]: this.setShowComponent
		});
	}

	@action
	setShowComponent() {
		this.showComponent = true;
	}

	@action
	closeModel() {
		this.showComponent = false;
		this.iframe.triggerEvent(IFRAME_EVENTS.CLOSE);
	}
}

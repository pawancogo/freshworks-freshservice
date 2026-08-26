import Controller from '@ember/controller';
import { action } from "@ember/object";
import { tracked } from "@glimmer/tracking";
import { inject as service } from "@ember/service";
import { IFRAME_CHANNEL_LIST, IFRAME_EVENTS } from "freshservice/constants/iframe";

export default class ChangeDetailsDevopsNewAndMoreModalController extends Controller {

	@tracked showModal = false;
	@tracked mode;
	@tracked entityType;

	@service iframe;
	@service intl;

	get modalTitle() {
		return this.mode === 'add-new' ? this.intl.t('fs.form.button.add_new') : this.intl.t('fs.common.view_more');
	}

	constructor() {
		super(...arguments);
		this.iframe.registerIframeEvent(IFRAME_CHANNEL_LIST.DEVOPS_NEW_AND_MORE, {
			[IFRAME_EVENTS.OPEN]: this.openModal
		});
		this.iframe.triggerEvent([IFRAME_EVENTS.COMPONENT_LOADED]);
	}

	@action
	openModal({ mode, entityType }) {
		this.mode = mode;
		this.showModal = true;
		this.entityType = entityType;
	}

	@action
	closeModal() {
		this.showModal = false;
		this.iframe.triggerEvent([IFRAME_EVENTS.CLOSE]);
	}

	@action
	showToasterMsg(msg, type) {
		this.iframe.triggerEvent([IFRAME_EVENTS.TOASTER_MSG], {
			msg,
			type
		});
	}

}

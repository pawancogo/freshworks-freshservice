import Controller from '@ember/controller';

import { action } from "@ember/object";
import { tracked } from "@glimmer/tracking";
import { inject as service } from '@ember/service';
import { MAX_SKILLS_LIMIT } from 'freshservice/constants/admin/manage-skills';
import { IFRAME_CHANNEL_LIST, IFRAME_EVENTS } from "freshservice/constants/iframe";

export default class AgentsSkillsAssociateController extends Controller {
	@service iframe;
	@service intl;

	maxSkillLimit = MAX_SKILLS_LIMIT;

	@tracked isModalOpen;

	get actionHandlers() {
		return {
			PAGE_TOGGLE: this.onPageToggle
		}
	}

	constructor() {
		super(...arguments);
		this.iframe.registerIframeEvent(IFRAME_CHANNEL_LIST.USER_SKILLS_ASSOCIATE, {
			[IFRAME_EVENTS.UPDATED]: this.onUpdateMessageHandler
		});
	}

	@action
	closeModal() {
		this.iframe.triggerEvent([IFRAME_EVENTS.CLOSE], {});
	}

	@action
	flashMessageHandler(type, message) {
		this.iframe.triggerEvent([IFRAME_EVENTS.TOASTER_MSG], {
			type,
			message
		});
	}

	@action
	onUpdateMessageHandler(payload) {
		this.actionHandlers[payload.updateActionType]?.(payload.data);
	}

	@action
	onPageToggle(data) {
		this.isModalOpen = data.isShow;
	}

	@action
	afterAssociateSkillsSuccess() {
		this.iframe.triggerEvent([IFRAME_EVENTS.CLOSE], {
			actionType: 'SKILLS_SAVED_SUCCESS'
		});
	}
}

import Route from '@ember/routing/route';

import { action } from "@ember/object";
import { inject as service } from '@ember/service';
import { MODULE_URLS } from 'freshservice/utils/common';
import { IFRAME_CHANNEL_LIST, IFRAME_EVENTS } from "freshservice/constants/iframe";

export default class AgentsSkillsAssociate extends Route {
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service intl;

	beforeModel(transition) {
		const hasAccess = this.currentAccount.hasTempFeature('itsm_irp_agent_skills') && this.currentUser.hasAbility('manage_agent_skills', this.currentAccount.currentWorkspaceId);

		if(!hasAccess) {
			transition.abort();
			this.triggerRedirectInLegacy(MODULE_URLS.agents, this.intl.t('fs.errors.not_allowed'));
		}
	}

	async model() {
		/**
		 * When the "view agent" privilege is set at the workspace level (and not account-wide),
		 * the agent get API fails during validation. Hence, we are returning only the agentId
		 * and not triggering the private GET API, as other agent properties are not used.
		 */
		const agentId = this.paramsFor("agents-skills").id;
		return {
			id: agentId
		}
	}

	@action
	triggerRedirectInLegacy(urlPath, message) {
		window.parent?.postMessage({ 
			action: IFRAME_EVENTS.CLOSE,
			channel: IFRAME_CHANNEL_LIST.USER_SKILLS_ASSOCIATE,
			payload: {
				actionType: 'REDIRECT_ON_ERROR',
				redirectUrl: `/${urlPath}`,
				message
			}
		}, window.location.origin);
	}
}

import Component from '@glimmer/component';

import { reads } from "macro-decorators";
import { tracked } from "@glimmer/tracking";
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class ModuleTicketsDetailsAgentCollisionComponent extends Component {
	@service store;
	@service currentUser;
	@service agentsGroups;

	@service("sockets.ticket-details-agent-collision-rts") _agentCollisionRts;

	@reads("currentUser.isRtl") isRtl;

	@tracked viewingAgents = [];
	@tracked replyingAgents = [];

	get viewerIds() {
		return this._agentCollisionRts.viewersIds;
	}

	get replierIds() {
		return this._agentCollisionRts.repliersIds;
	}

	get viewersCount() {
		return this.viewerIds?.length || 0;
	}

	get repliersCount() {
		return this.replierIds?.length || 0;
	}

	get activeAgents() {
		return this.store.peekAll('agent').filterBy('deleted', false);
	}

	@action
	populateViewers() {
		if(this.viewerIds) {
			this.viewingAgents = this.filterAgents(this.viewerIds);
			this.updateAvatarUrl(this.viewingAgents);
		}
	}

	@action
	populateRepliers() {
		if(this.replierIds) {
			this.replyingAgents = this.filterAgents(this.replierIds);
			this.updateAvatarUrl(this.replyingAgents);
		}
	}

	// TODO: The Avatar URL fetching should be removed once handled inside in `<AppComponents::AvatarUser>`
	async updateAvatarUrl(agents) {
		let agentObj = null;
		for(agentObj of agents.toArray()) {
			let imgURL = await this.agentsGroups.getAvatarUrl.perform(agentObj.id);
			agentObj.avatarUrl = imgURL;
		}
	}

	filterAgents(agentIds) {
		return this.activeAgents.filter((agent) => (agentIds.includes(agent.id)));
	}
}

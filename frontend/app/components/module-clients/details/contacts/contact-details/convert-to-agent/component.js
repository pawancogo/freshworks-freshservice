import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { openUrl } from 'freshservice/utils/common';

export default class ConvertToAgentComponent extends Component {
	@service flashMessages;
	@service fetch;
	@service intl;

	@action
	convertToAgentAction(agentType) {
		this.addMember.perform(agentType);
	}

	get requesterId() {
		return this.args.requesterId;
	}

	@task(function* (agentType) {
		const isOccasionalAgent = agentType === 'occasional';
		yield this.fetch
			.request(`requesters/${this.requesterId}/convert_to_agent`, {
				method: 'PUT',
				headers: {
					accept: 'application/json; charset=utf-8',
					'Content-Type': 'application/json; charset=utf-8',
				},
				body: { occasional: isOccasionalAgent },
			})
			.then((response) => {
				const agentId = response?.agent?.agent_id;
				if (!agentId) {
					throw new Error('Agent ID not found in response');
				}
				this.flashMessages.success(
					this.intl.t('fs.flash.to_agent_esm_msp')
				);
				openUrl('agents', agentId);
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			});
	})
	addMember;
}

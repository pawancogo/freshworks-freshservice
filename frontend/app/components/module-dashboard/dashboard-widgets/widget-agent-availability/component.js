import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { agentAvailabilityPrefOptions } from 'freshservice/constants/dashboard/widget-library';

export default class WidgetAgentAvailComponent extends Component {
	@service fetch;
	@service dashboard;
	@service currentUser;
	@service store;
	@service agentsGroups;
	@service currentAccount;
	@service exceptionHandler;
	@service intl;

	@tracked toggleMoreInfoModal = false;
	@tracked moreInfoData = null;

	isAvailabilityPreferenceEnabled = this.currentAccount.hasTempFeature('itsm_agent_avail_pref');
	preferenceOptions = agentAvailabilityPrefOptions(this.intl);

	get widgetData() {
		return this.args.widget.widgetData[0] || this.args.widget.widgetData;
	}

	get isFeatureEnabled() {
		return this.dashboard.isRoundRobinEnabled();
	}

	get isInactive() {
		return (this.widgetData.error || !this.args.widget.active);
	}

	get canShowModalBody() {
		return !(this.loadMoreInfo.isRunning || this.agentsGroups.isRunning);
	}

	@action
	changeAgentPreference(agentId, value) {
		this.fetch.request(`agents/${agentId}/update_availability_mode`,{
			method: 'PATCH',
			body: { availability_mode: value.availability_mode }
		})
		.then(() => {
			//Update the Agent availability widget values based on user selection
			this.args.currentDashboard.getWidgetData({type: 'agent_availability'}).then(widgetResult => {
				this.store.pushPayload({widgets: widgetResult.widgets});
			})
		})
		.catch(err => {
			this.exceptionHandler.handleException(err);
		});
	}

	@action
	showMoreInfo() {
		if(this.args.isEdit) {
			return;
		}

		// NOTE: Unused variable - This is to trigger the agent group service
		this.isAgentGroupRunning = this.agentsGroups.isRunning;

		this.moreInfoData = null;
		this.loadMoreInfo.perform();
		this.toggleMoreInfoModal = true;
	}

	@action
	toggleAgentAvail(agentId, value) {
		this.fetch.request(`/agents/${agentId}/toggle_availability`,{
			method: 'POST',
			body: { value: value }
		}, true)
		.then(() => {
			this.args.currentDashboard.getWidgetData({type: 'agent_availability'})
				.then(widgetResult => {
						this.store.pushPayload({widgets: widgetResult.widgets});
				})
		})
	}

	@(task(function* () {
		yield this.args.currentDashboard.getAvailableAgents({
			type: 'agent_availability',
			fetch_details: true,
			group: this.args.widget.configData.group
		}).then(data => {
			this.moreInfoData = data.preview_data.agents;
		});
	}).drop()) loadMoreInfo;

}

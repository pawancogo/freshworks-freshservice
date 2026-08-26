import Component from '@glimmer/component';

import ENV from 'freshservice/config/environment';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { isArray, A } from '@ember/array';
import { task } from 'ember-concurrency';
import { mapBy } from 'macro-decorators';
import { action } from '@ember/object';
import constructBusinessRuleErrorMessage from 'freshservice/utils/handle-business-rule-errors';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { getPrivilegedWsId } from 'freshservice/utils/workspace';

const SCENARIO_EXECUTE_URL = `tickets/execute_scenario`;

export default class ExecuteScenarioComponent extends Component {

	selectedEntities = isArray(this.args.selectedEntities)
		? A([...this.args.selectedEntities])
		: A([this.args.selectedEntities]);

	@service intl;
	@service store;
	@service flashMessages;
	@service fetch;
	@service currentAccount;
	@service currentUser;
	@service('module-fields') moduleFieldsService;

	@tracked fetchedScenarios = [];
	@tracked searchName = '';
	workspaceId = +this.args.workspaceId;

	@mapBy('selectedEntities', 'displayId') selectedIds;

	constructor() {
		super(...arguments);
		this.loadScenarios.perform();
	}

	get scenarioWorkspaceId(){
		let permissions = (name) => this.currentUser.userData.privileged_workspaces[name] || [];
		let allowedWorkspaces = [
			...permissions('view_admin'),
			...permissions('manage_scenario_automation_rules'),
			...permissions('edit_ticket_properties')
		];
		return getPrivilegedWsId(this.workspaceId, allowedWorkspaces);
	}

	get manageTicketWorkspaces(){
		return this.currentUser.userData.privileged_workspaces['manage_tickets'];
	}

	get scenarioNewUrl(){
		return `${window.location.origin}${ENV.workspacePath}${this.scenarioWorkspaceId}/admin/scenario_automations/new`;
	}

	/* 
        This method has been overridden in MSP mode,
        Ensure any further changes are updated in the overridden component class inside the msp folder.
    */
	get defaultQueryParams() {
		return {};
	}

	@(task(function* () {
		let scenarioResponse = this.store.peekAll('scenario-automation');

		if (scenarioResponse.length) {
			this.fetchedScenarios = this.getScenariosByWorkspce(scenarioResponse);
		} else {
			yield this.store.query('scenario-automation', { ...this.defaultQueryParams })
				.then(scenarios => {
					this.fetchedScenarios = this.getScenariosByWorkspce(scenarios);
				})
				.catch(() => {
					this.flashMessages.clearMessages();
					this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
				});
		}
	}).drop()) loadScenarios;

	get updatedScenarios() {
		if (this.searchName.trim().length > 1) {
			const searchTerm = this.searchName.trim().toLowerCase();
			const includesCheck = (s) => s.name.toLowerCase().includes(searchTerm) || s.description?.toLowerCase().includes(searchTerm);

			return this.fetchedScenarios.filter(includesCheck);
		}

		return this.fetchedScenarios;
	}

	@action
	clearSearch() {
		this.searchName = '';
	}

	getScenariosByWorkspce(scenarios){
		if(scenarios && this.currentAccount.isMultiWorkspaceMode){
			if(this.workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID){ // if all workspace is the filter
				if(this.manageTicketWorkspaces.includes(GLOBAL_WORKSPACE_DISPLAY_ID)){
					return scenarios;  // show all scenarios, if user has access to global workspace
				}
				// show scenarios based on user acess
				return scenarios.filter(item => this.manageTicketWorkspaces.includes(item.workspaceId));
			}
			return scenarios.filterBy('workspaceId', this.workspaceId); // show workspace specific scenarios
		}
		return scenarios;
	}

	@(task(function* (currentScenario) {

		yield this.fetch
			.request(SCENARIO_EXECUTE_URL,
			{ method: "PUT", body: { scenario_id: parseInt(currentScenario.id), ids: this.selectedIds } })
			.then(() => {
				if(this.args.isShowPage) {
					this.flashMessages.success(this.intl.t('fs.tickets.details.quick_actions.exec_scenario_success_message',
					{ rule_name: currentScenario.name, humanDisplayId: this.selectedEntities[0]?.humanDisplayId }), { htmlSafe: true });
				} else {
					this.flashMessages.success(this.intl.t('fs.tickets.bulk_actions.success_message',
					{ rule_name: currentScenario.name, count: this.selectedIds.length }), { htmlSafe: true });
				}
			})
			.catch((errorScenarioResponse) => {
				this.flashMessages.clearMessages();
				if (errorScenarioResponse.errors) {
					if(errorScenarioResponse.errors[0].code === 'access_denied') {
						this.flashMessages.danger('fs.tickets.errors.invalid_privilege');
					}
					else if (errorScenarioResponse.errors[0].code === 'violated_business_rules') {
						let formFieldHash = this.moduleFieldsService.ticketFormFieldHash;
						let errorMsg = constructBusinessRuleErrorMessage(errorScenarioResponse.errors[0], this.intl, formFieldHash);
						this.flashMessages.danger(errorMsg);
					}
				} else {
					this.flashMessages.danger(
						this.intl.t("fs.errors.something_went_wrong")
					)
				}
			});

		this.args.resetSelectionCallback?.();
		this.args.completionCallback?.();
	}).drop())
	saveAction;
}

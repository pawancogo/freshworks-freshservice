import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { PREVIEW_RULE_CONFIGS, PREVIEW_RULE_RESULT_ICONS_MAP } from 'freshservice/constants/admin/assignment-policies';


export default class AdminAssignmentPoliciesPreviewRuleExecutorComponent extends Component {
	@service workspaces;
	@service currentAccount;
	@service fetch;
	@service flashMessages;
	@service intl;

	@tracked errorOccurredInPreview;

	currentWorkspaceId = this.currentAccount.currentWorkspaceId;

	get assignmentConfig() {
		return this.args.policyConfig?.data?.assignment_config;
	}

	get currentWorkspace() {
		return this.workspaces.getWorkspaceObjectById(this.currentWorkspaceId);
	}

	get scoreBasedSortedConfig() {
		return [
			{
				...PREVIEW_RULE_CONFIGS.load,
				...this.composeResultStateMap(PREVIEW_RULE_CONFIGS.load.id),
				score: this.assignmentConfig?.load_score
			},
			{
				...PREVIEW_RULE_CONFIGS.skill,
				...this.composeResultStateMap(PREVIEW_RULE_CONFIGS.skill.id),
				score: this.assignmentConfig?.skill_score
			}
		].filter((config) => config.score)
			.sort((a, b) => b.score - a.score);
	}

	get activeRules() {
		let rules = []

		if (this.assignmentConfig?.availability) {
			rules.push({
				...PREVIEW_RULE_CONFIGS.work_schedule_agents,
				...this.composeResultStateMap(PREVIEW_RULE_CONFIGS.work_schedule_agents.id)
			});
		} else {
			rules.push({
				...PREVIEW_RULE_CONFIGS.workspace_all_agents,
				...this.composeResultStateMap(PREVIEW_RULE_CONFIGS.workspace_all_agents.id)
			});
		}

		rules.push(...this.scoreBasedSortedConfig);

		return rules;
	}

	get isLoadingResult() {
		return this.fetchPreviewResult.isRunning;
	}

	get selectedAgent() {
		const executionResult = this.fetchPreviewResult.lastSuccessful?.value;
		return executionResult?.meta?.agents.find((agent) => agent.id === executionResult.selected_agent);
	}

	constructor() {
		super(...arguments);
		this.fetchPreviewResult.perform();
	}

	composeResultStateMap(ruleId) {
		const keyPrefix = 'fs.assignment_policies.preview_policy';
		const resultState = ['loading', 'no_match_found', 'available_count'];
		return resultState.reduce((acc, state) => {
			acc[state] = {
				...PREVIEW_RULE_RESULT_ICONS_MAP[state],
				messageKey: `${keyPrefix}.${ruleId}.${state}`
			}
			return acc;
		}, {})
	}

	@task(function* () {
		try {
			const response = yield this.fetch.request(`ws/${this.currentAccount.currentWorkspaceId}/assignment-policies/preview?ticket_id=${this.args.selectedEntity.id}`, {
				method: 'POST',
				body: this.args.policyConfig
			});

			return response;
		} catch {
			this.errorOccurredInPreview = true;
		}
	}).drop() fetchPreviewResult;
}

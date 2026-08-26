import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { LEARN_MORE_LINK, INTRO_LINK } from 'freshservice/constants/admin/assignment-policies';
export default class AssignmentPolicyComponent extends Component {
	@tracked assignmentPolicies = [];
	@tracked currentPage = 1;
	@tracked totalItems;
	@tracked policyToDelete;
	@tracked initialLoad = true;
	@tracked isDltModalVisible;
	@tracked isReorder = false;

	perPage = this.args.perPage || 30;
	wsPrefix = workspaceUrlPrefix();
	learnMoreLink = LEARN_MORE_LINK;
	introLink = INTRO_LINK;

	@service fetch;
	@service flashMessages;
	@service intl;
	@service currentUser;
	@service currentAccount

	constructor() {
		super(...arguments);
		this.fetchPolicies.perform();
	}

	get canAddPolicy() {
		return this.currentUser.hasAbility('create_assignment_policies', this.currentAccount.currentWorkspaceId);
	}

	get canDltPolicy() {
		return this.currentUser.hasAbility('delete_assignment_policies', this.currentAccount.currentWorkspaceId);
	}

	get canEditPolicy() {
		return this.currentUser.hasAbility('edit_assignment_policies', this.currentAccount.currentWorkspaceId);
	}

	get showReorderBtn() {
		const activePolicies = this.assignmentPolicies.filter(policy => policy.active);
		return this.canEditPolicy && activePolicies.length > 1;
	}

	get showNoPermissionMessage() {
		return !this.canAddPolicy && !this.canEditPolicy && !this.canDltPolicy;
	}

	get policyGroupingEnabled() {
		return this.currentAccount.hasTempFeature('itsm_policy_grouping');
	}

	get deactivatedPoliciesTooltipMessage() {
		if(!['Enterprise'].includes(this.currentAccount.subscription?.subscription_plan)) {
			return this.intl.t('fs.assignment_policies.account_downgrade_tooltip');
		} else if(!this.currentAccount.isFreddyAgentSkillEnabled) {
			return this.intl.t('fs.assignment_policies.skill_freddy_disabled_tooltip');
		} else {
			return this.intl.t('fs.assignment_policies.migration_in_progress_tooltip');
		}
	}

	@action
	onPageChange(page) {
		this.currentPage = page;
		this.fetchPolicies.perform();
	}

	handleError(err) {
		const errorMsg = err.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
		this.flashMessages.danger(errorMsg);
	}

	@action
	togglePolicy(policy) {
		this.fetch.request(`${this.wsPrefix}assignment-policies/${policy.id}/toggle`, {
			method: 'PUT',
			body: {
				active: !policy.active,
			}
		})
		.then(() => {
			this.fetchPolicies.perform();
			const successMsg = policy.active ? 'fs.assignment_policies.policy_disabled' : 'fs.assignment_policies.policy_enabled'
			this.flashMessages.success(this.intl.t(successMsg));
		})
		.catch(err => {
			this.handleError(err);
		})
	}

	@action
	toggleReorder() {
		this.isReorder = !this.isReorder;
		if(!this.isReorder) {
			this.currentPage = 1;
			this.fetchPolicies.perform();
		}
	}

	@(task(function* () {
		yield this.fetch.request(`${this.wsPrefix}assignment-policies?page=${this.currentPage}`)
			.then(res => {
				this.assignmentPolicies = res.policies;
				this.totalItems = res.meta.total_entries;
				this.initialLoad = false;
			})
			.catch(err => {
				this.handleError(err);
			})
		}).drop())
	fetchPolicies;

	@action
	showDltModal(policy) {
		this.policyToDelete = policy;
		this.isDltModalVisible = true;
	}

	@(task(function* () {
		yield this.fetch.request(`${this.wsPrefix}assignment-policies/${this.policyToDelete.id}`, {
			method: 'DELETE'
		})
			.then(() => {
				this.flashMessages.success(this.intl.t('fs.assignment_policies.delete_success_msg'));
				this.policyToDelete = null;
				this.isDltModalVisible = false;
				this.fetchPolicies.perform();
			})
			.catch(err => {
				this.handleError(err);
			})
	}).drop())
	onDeleteConfirm;
}

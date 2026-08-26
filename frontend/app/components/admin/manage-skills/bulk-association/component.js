import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';

import { BULK_ASSOC_SKILL_TYPES, PROFICIENCY } from 'freshservice/constants/admin/manage-skills';

export default class AdminManageSkillsBulkAssociationComponent extends Component {
	@service intl;
	@service fetch;
	@service flashMessages;

	@tracked selectedExpertSkills = [];
	@tracked selectedIntermediateSkills = [];
	@tracked selectedBeginnerSkills = [];

	skillTypes = BULK_ASSOC_SKILL_TYPES;

	get allSelectedSkills() {
		return [
			...this.selectedExpertSkills.map(skill => ({ id: skill.id, proficiency: PROFICIENCY.EXPERT })),
			...this.selectedIntermediateSkills.map(skill => ({ id: skill.id, proficiency: PROFICIENCY.INTERMEDIATE })),
			...this.selectedBeginnerSkills.map(skill => ({ id: skill.id, proficiency: PROFICIENCY.BEGINNER }))
		];
	}

	get selectedSkillIds() {
		return this.allSelectedSkills.map(skill => skill.id);
	}

	get maxSkillCalculationPerAgent() {
		if (!this.args.selectedAgentIds.length) {
			return this.args.maxSkillsLimit;
		}

		return Math.floor(this.args.maxSkillsLimit / this.args.selectedAgentIds.length);
	}

	get maxSkillLimitReached() {
		const totalSelectedSkills = this.allSelectedSkills.length;
		const agentCount = this.args.selectedAgentIds.length;
		const totalAssociations = agentCount > 0 ? agentCount * totalSelectedSkills : totalSelectedSkills;

		return totalAssociations > this.args.maxSkillsLimit;
	}

	get isSubmitDisabled() {
		const totalSelectedSkills = this.allSelectedSkills.length;
		return totalSelectedSkills === 0 || this.maxSkillLimitReached || this.submitBulkAssociation.isRunning;
	}

	@task(function* () {
		try {
			const agentIds = this.args.selectedAgentIds || [];
			const associations = agentIds.flatMap(agentId =>
				this.allSelectedSkills.map(skill => ({
					agent_id: agentId,
					proficiency: skill.proficiency,
					skill_id: skill.id
				}))
			);

			const response = yield this.fetch.request('skills/agent-skills/associate', {
				method: 'PUT',
				body: { agent_skills: associations }
			});

			const { successful_count = 0 } = response;

			if (successful_count > 0) {
				let successMessage = {
					key: 'fs.assignment_policies.manage_skills.bulk_associate_success',
					count: agentIds.length
				}

				if(this.args.isInlineAssociation) {
					successMessage = {
						key: 'fs.assignment_policies.manage_skills.agent_skills_associate_success',
						count: successful_count
					}
				}

				this.flashMessageHandler('success', this.intl.t(successMessage.key, { count: successMessage.count }));
			}

			// Reset selected skills on successful submission
			this.resetSelectedSkills();
			this.args.afterSave();
		} catch {
			this.flashMessageHandler('danger', this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable() submitBulkAssociation;

	@action
	onSkillSelectionChange(skillType, selectedSkills) {
		// Update the appropriate tracked property
		switch (skillType) {
			case 'expert':
				this.selectedExpertSkills = selectedSkills;
				break;
			case 'intermediate':
				this.selectedIntermediateSkills = selectedSkills;
				break;
			case 'beginner':
				this.selectedBeginnerSkills = selectedSkills;
				break;
		}
	}

	@action
	resetSelectedSkills() {
		this.selectedExpertSkills = [];
		this.selectedIntermediateSkills = [];
		this.selectedBeginnerSkills = [];
	}

	@action
	closeConfirmModal() {
		// Reset all selected skills
		this.resetSelectedSkills();
		this.args.onClose();
	}

	@action
	flashMessageHandler(type, message) {
		if(this.args.flashMessageHandler) {
			this.args.flashMessageHandler(type, message);
		}
		else {
			this.flashMessages[type](message);
		}
	}
}
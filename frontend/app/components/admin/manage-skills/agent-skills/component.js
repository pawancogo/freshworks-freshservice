import Component from '@glimmer/component';
import htmlEscape from 'freshservice/utils/html-escape';

import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { SKILL_ENABLE_DEFAULT_PROFICIENCY_UPDATE_CONFIG, SKILL_ENABLE_PROFICIENCY_UPDATE_TYPE, MAX_SKILLS_LIMIT } from 'freshservice/constants/admin/manage-skills';

export default class AdminManageSkillsAgentSkillsComponent extends Component {
    @service intl;
    @service manageSkills;
    @service flashMessages;

    @tracked showAssociateButton;
    @tracked isInlineAction = false; // to check if the action is inline or bulk
    @tracked onCancelConfirmCB; // callback once click on cancel button in the confirm modal
    @tracked bulkSelectedAgentSkills = [];
    @tracked isConfirmDissociateModalOpen = false;
    @tracked isConfirmSkillEnableModalOpen = false;
    @tracked proficiencyUpdateConfig = SKILL_ENABLE_DEFAULT_PROFICIENCY_UPDATE_CONFIG;
    @tracked isAssociateSkillsModalOpen;

    skillEnableUpdateTypes = SKILL_ENABLE_PROFICIENCY_UPDATE_TYPE;
    maxSkillsLimit = MAX_SKILLS_LIMIT;
    listParentContainer = '.manage-agent-skills-slider';

    get selectedAgent() {
        return this.args.selectedAgent;
    }

    get firstSelectedSkill() {
        return this.bulkSelectedAgentSkills?.[0];
    }

    get dissociateConfirmDialogMessage() {
        const baseI18nKey = 'fs.assignment_policies.manage_skills.dissociate_confirm_dialog';

        return this.isInlineAction
            ? this.intl.t(`${baseI18nKey}.message_inline`, { skillTitle: htmlEscape(`${this.firstSelectedSkill.intent} | ${this.firstSelectedSkill.entities}` ) })
            : this.intl.t(`${baseI18nKey}.message_bulk`, { count: this.bulkSelectedAgentSkills.length });
    }

    get enableConfirmationDialogMessage() {
        const baseI18nKey = 'fs.assignment_policies.manage_skills.enable_skill_dialog';
        const disabledSkillCount = this.bulkSelectedAgentSkills.filter((skill) => !skill.enable).length;

        return this.isInlineAction
            ? this.intl.t(`${baseI18nKey}.sub_title_inline`)
            : this.intl.t(`${baseI18nKey}.sub_title_bulk`, { count: disabledSkillCount });
    }

    // task to dissociate agent skills
    @task(function* (listApi) {
        try {
            const response  = yield this.manageSkills.dissociateAgentSkills(this.selectedAgent.id, this.bulkSelectedAgentSkills);
            let successMessage = this.intl.t('fs.assignment_policies.manage_skills.dissociate_confirm_dialog.success_bulk_msg', { count: response.successful_count });

            this.bulkSelectedAgentSkills = [];
            this.isConfirmDissociateModalOpen = false;
            if(this.isInlineAction) {
                successMessage = this.intl.t('fs.assignment_policies.manage_skills.dissociate_confirm_dialog.success_inline_msg');
            }
            this.flashMessages.success(successMessage);
            listApi.refreshList();
        } catch {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        }
    }).restartable() bulkDissociate;

    @task(function* (listApi) {
        try {
            let updatedSkills = [];

            if(this.proficiencyUpdateConfig.updateType === SKILL_ENABLE_PROFICIENCY_UPDATE_TYPE.MANUAL) {
                updatedSkills = this.bulkSelectedAgentSkills.map((skill) => ({
                    agent_id: this.selectedAgent.id,
                    skill_id: skill.id,
                    proficiency: this.proficiencyUpdateConfig.proficiency,
                    proficiency_updated_manually: true,
                }));
            } else {
                updatedSkills = this.bulkSelectedAgentSkills.map((skill) => ({
                    agent_id: this.selectedAgent.id,
                    skill_id: skill.id,
                    proficiency_updated_manually: false,
                }));
            }
            const response = yield this.manageSkills.enableAgentSkills(updatedSkills);
            let successMessage = this.intl.t('fs.assignment_policies.manage_skills.enable_skills.bulk_success', { count: response.successful_count });

            if(this.isInlineAction) {
                successMessage = this.intl.t('fs.assignment_policies.manage_skills.enable_skills.inline_success');
            }
            this.bulkSelectedAgentSkills = [];
            this.onCancelConfirmCB = null; // once success, reset the callback;
            this.isConfirmSkillEnableModalOpen = false;
            this.proficiencyUpdateConfig = SKILL_ENABLE_DEFAULT_PROFICIENCY_UPDATE_CONFIG;
            this.flashMessages.success(successMessage);
            listApi.refreshList(); // refresh the list view
        } catch {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        }
    }).restartable() bulkEnable;

    @action
    showTopAssociateBtn(isShow) {
        this.showAssociateButton = isShow;
    }

    @action
    showConfirmDissociateModal({ skills, isInlineAction }) {
        this.bulkSelectedAgentSkills = skills;
        this.isInlineAction = isInlineAction;
        this.isConfirmDissociateModalOpen = true;
    }

    @action
    showConfirmSkillEnableModal({ skills, isInlineAction, onCancelConfirmCB }) {
        this.bulkSelectedAgentSkills = skills;
        this.isInlineAction = isInlineAction;
        this.onCancelConfirmCB = onCancelConfirmCB;
        // update the proficiency configs
        if(isInlineAction) {
            this.proficiencyUpdateConfig = {
                ...this.proficiencyUpdateConfig,
                proficiency: skills[0].proficiency
            }
        }
        this.isConfirmSkillEnableModalOpen = true;
    }

    @action
    closeConfirmModal() {
        this.isConfirmDissociateModalOpen = false;
        this.isConfirmSkillEnableModalOpen = false;
        this.bulkSelectedAgentSkills = [];
        this.proficiencyUpdateConfig = SKILL_ENABLE_DEFAULT_PROFICIENCY_UPDATE_CONFIG;
        this.isInlineAction = false;
        this.onCancelConfirmCB?.(); // invoke the callback -> onclick on cancel button in the confirm modal
        this.onCancelConfirmCB = null; // reset to null, after close
    }

    @action
    onProficiencyUpdateTypeChange(proficiencyUpdateType, proficiencyLevel) {
        this.proficiencyUpdateConfig = {
            updateType: proficiencyUpdateType,
            proficiency: proficiencyLevel
        }
    }

    @action
    showAssociateSkillModal(open) {
        this.isAssociateSkillsModalOpen = open;
    }

    @action
    afterAssociateSkillsSuccess(listApi) {
        this.isAssociateSkillsModalOpen = false;
        listApi.refreshList();
    }
}

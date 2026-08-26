import Component from '@glimmer/component';
import { next } from '@ember/runloop';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class AdminManageSkillsTableCellSkillStatusComponent extends Component {
    @tracked isEnabled = this.args.value;

    @service intl;
    @service manageSkills;

    tableApis = this.args.options.config;

    get isSuggestProficiencyDiffers() {
        const skill = this.args.row;

        return skill.fs_proficiency_suggestion !== skill.proficiency;
    }

    @action
    onChange(isEnabled) {
        this.isEnabled = isEnabled;
        if(isEnabled) {
            if(this.isSuggestProficiencyDiffers) {
                // show the confirm modal to enable with proficiency
                this.tableApis.showConfirmSkillEnableModal?.({
                    skills: [this.args.row],
                    isInlineAction: true,
                    onCancelConfirmCB: this.resetSkillStatus,
                    listApi: this.tableApis
                });
            } else {
                // enable the skills, if proficiency is same as suggested proficiency
                this.enableSkill(this.args.row);
            }
        } else {
            // disable the skill
            this.disableSkill(this.args.row);
        }
    }

    /**
     * action to enable the skill
     * @param {object} skill - skill object
     */
    @action
    async enableSkill(skill) {
        try {
            const updatedSkill = {
                agent_id: this.tableApis.selectedAgent.id,
                skill_id: skill.id
            };

            await this.manageSkills.enableAgentSkills([updatedSkill]);
            this.tableApis.flashMessageHandler?.('success', this.intl.t('fs.assignment_policies.manage_skills.enable_skills.inline_success'));
            this.tableApis.refreshList?.();
        } catch {
            // reset the skill status to false, as error occurs while enabling the skill
            this.resetSkillStatus();
            this.tableApis.flashMessageHandler?.('danger', this.intl.t('fs.errors.something_went_wrong'));
        }
    }

    /**
     * action to disable the skill
     * @param {object} skill - skill object
     */
    @action
    async disableSkill(skill) {
        try {
            const updatedSkills = {
                agent_id: this.tableApis.selectedAgent.id,
                skill_id: skill.id
            };

            await this.manageSkills.disableAgentSkills([updatedSkills]);
            this.tableApis.flashMessageHandler?.('success', this.intl.t('fs.assignment_policies.manage_skills.disable_skills.inline_success'));
            this.tableApis.refreshList?.();
        } catch {
            // reset the skill status to true, as error occurs while disabling the skill
            this.resetSkillStatus();
            this.tableApis.flashMessageHandler?.('danger', this.intl.t('fs.errors.something_went_wrong'));
        }
    }

    /**
     * reset the skill status to original status
     */
    @action
    resetSkillStatus() {
        // wrap the reset in next to ensure it runs in the next run loop
        next(() => {
            this.isEnabled = this.args.value;
        });
    }
}

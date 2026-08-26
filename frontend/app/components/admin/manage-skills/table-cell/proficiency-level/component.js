import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
export default class AdminManageSkillsTableCellProficiencyLevelComponent extends Component {
    @service intl;
    @service manageSkills;
    tableApis = this.args.options.config;

    get skill() {
        return this.args.row;
    }

    get canEdit() {
        return this.skill.enable && this.tableApis.permissions.canEdit;
    }

    @action
    async onProficiencyChange(proficiency) {
        // update only if the skill is enabled
        if(this.canEdit) {
            const updatedSkillHash = {
                agent_id: this.tableApis.selectedAgent.id,
                skill_id: this.skill.id,
                proficiency: proficiency,
                proficiency_updated_manually: true
            }

            try {
                await this.manageSkills.updateAgentSkill(updatedSkillHash);
                this.tableApis.flashMessageHandler?.('success', this.intl.t('fs.assignment_policies.manage_skills.proficiency_update_success'));
                // refresh the list to fetch latest skills
                this.tableApis.refreshList?.();
            } catch {
                this.tableApis.flashMessageHandler?.('danger', this.intl.t('fs.errors.something_went_wrong'));
            }
        }
    }
}

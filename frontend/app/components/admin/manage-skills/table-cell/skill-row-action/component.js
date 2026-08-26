import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { LEARN_MORE_LINK } from 'freshservice/constants/admin/assignment-policies';
export default class AdminManageSkillsTableCellSkillRowActionComponent extends Component {
    @service intl;
    @service manageSkills;
    @service currentUser;

    tableApis = this.args.options.config;

    get isAssociatedBySystem() {
        return this.args.row.associated_by_system;
    }

    get canBeDissociated() {
        return this.args.row.can_be_disassociated;
    }

    get dissociateTooltipText() {
        const baseI18nKey = 'fs.assignment_policies.manage_skills.dissociate_skill_tooltip';

        // if the skill is associated by system, then show the tooltip for that
        if (this.isAssociatedBySystem) {
            return this.intl.t(`${baseI18nKey}.by_system`);
        }
        // if the skill can be dissociated, then show the default tooltip
        return this.args.row.can_be_disassociated ? this.intl.t(`${baseI18nKey}.default`) : this.intl.t(`${baseI18nKey}.recently_used_skills`, { learnMoreLink: LEARN_MORE_LINK });
    }

    get dissociateButtonId() {
        return `dissociate-skill-btn-${this.args.row.id}`;
    }

    get canPerformDissociateAction() {
        return !this.isAssociatedBySystem && this.canBeDissociated;
    }

    get showAsTooltip() {
        return this.isAssociatedBySystem || this.canBeDissociated;
    }

    get tooltipSide() {
        return this.currentUser.isRtl ? 'top-start' : 'top-end'
    }

    @action
    showConfirmDissociateModal() {
        if(this.canPerformDissociateAction) {
            // send as array, as same api used for bulk dissociate, isInlineAction is true for inline action
            this.tableApis.showConfirmDissociateModal?.({ skills: [this.args.row], isInlineAction: true, listApi: this.tableApis });
        }
    }
}

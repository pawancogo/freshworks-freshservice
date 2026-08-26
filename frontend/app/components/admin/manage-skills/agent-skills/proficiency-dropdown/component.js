import Component from '@glimmer/component';

import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { PROFICIENCY_LEVELS } from 'freshservice/constants/admin/manage-skills';

export default class AdminManageSkillsAgentSkillsProficiencyDropdownComponent extends Component {
    @service currentUser;

    @reads('currentUser.isRtl') isRtl;

    get proficiencyLevel() {
        return PROFICIENCY_LEVELS.find(level => level.value === this.args.proficiency);
    }

    get allProficiencyLevels() {
        return PROFICIENCY_LEVELS;
    }

    get proficiencyLevelClass() {
        return this.proficiencyLevel?.badgeClass;
    }

    get isDisabled() {
        return !!this.args.disabled;
    }

    @action
    calculatePosition(trigger, content) {
        const { top, left, height, width } = trigger.getBoundingClientRect();
        const contentRect = content.getBoundingClientRect();
        const triggerClientTop = top + window.scrollY;
        const remainingBelow = document.querySelector(this.args.listParentContainer).scrollHeight - (triggerClientTop + height);
        let style = {
            left: left,
            top: top + height
        };

        // RTL alignment adjustment
        if (this.isRtl && width > contentRect.width) {
            style.left = left + width - contentRect.width;
        }

        if (remainingBelow < contentRect.height && triggerClientTop >= contentRect.height) {
            style.top = top - contentRect.height - 10;
        }

        return { style };
    }


    @action
    onProficiencyChange(proficiency, dropdown) {
        this.args.onProficiencyChange?.(proficiency.value);
        dropdown.actions.close();
    }
}

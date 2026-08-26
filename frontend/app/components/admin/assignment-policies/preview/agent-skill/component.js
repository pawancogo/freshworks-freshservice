import Component from '@glimmer/component';

import { PROFICIENCY_LEVELS } from 'freshservice/constants/admin/manage-skills';

const NOT_AVAILABLE = '--';

export default class AdminAssignmentPoliciesPreviewAgentSkillComponent extends Component {
    notAvailable = NOT_AVAILABLE;

    get proficiencyLevel() {
        return PROFICIENCY_LEVELS.find(level => level.value === this.args.agent?.skill?.proficiency);
    }

    get proficiencyLevelClass() {
        return this.proficiencyLevel?.badgeClass;
    }
}

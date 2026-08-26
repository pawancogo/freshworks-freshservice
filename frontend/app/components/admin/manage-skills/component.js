import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class AdminManageSkillsComponent extends Component {
    @tracked selectedAgent;
    @tracked isFilterOpen;
    @tracked preservedPaginationState = {
        currentPage: 1,
        searchTerm: '',
        filterQuery: []
    };

    get modelClassBindingClass() {
        const sliderWrapper = 'manage-skills-slider-wrapper';
        const currentSliderClass = this.selectedAgent ? 'manage-agent-skills-slider' : (this.isFilterOpen ? 'manage-skills-with-filter' : 'manage-skills-slider');
        return `${sliderWrapper} ${currentSliderClass}`;
    }

    get sideModalDirections() {
        return this.selectedAgent || this.isFilterOpen ? new String("right") : "right";
    }

    get overlayClassNames() {
        return ['ember-modal-overlay'];
    }

    @action
    handleShowAgentSkills(agent) {
        this.selectedAgent = agent;
    }

    @action
    updatePaginationState(state) {
        this.preservedPaginationState = {
            ...this.preservedPaginationState,
            ...state
        };
    }

    @action
    setIsFilterOpen(isOpen) {
        this.isFilterOpen = isOpen;
    }

    @action
    agentSkillsListBack() {
        this.selectedAgent = null;
        this.isFilterOpen = false;
    }
}

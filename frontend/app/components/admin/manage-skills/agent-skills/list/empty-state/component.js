import Component from '@glimmer/component';
import { htmlSafe } from '@ember/template';
import { inject as service } from '@ember/service';
import htmlEscape from 'freshservice/utils/html-escape';

export default class AgentSkillsListEmptyStateComponent extends Component {
  @service intl;

  get isSearching() {
    return this.args.searchTerm && this.args.searchTerm.trim().length > 0;
  }

  get isAllFilter() {
    return this.args.currentFilter?.value === 'all';
  }

  get currentState() {
    if (this.isSearching) {
      return 'search';
    } else if (!this.isAllFilter) {
      return 'not_all_filter';
    } else {
      return 'default';
    }
  }

  get emptyState() {
    const states = {
      default: {
        icon: '/a/assets/images/empty-states/agent-skill-empty.svg',
        message: this.intl.t('fs.assignment_policies.manage_skills.agent_skills_list_empty_state.default')
      },
      search: {
        icon: '/a/assets/images/empty-states/agent-skill-search-empty.svg',
        message: htmlSafe(this.intl.t('fs.assignment_policies.manage_skills.agent_skills_list_empty_state.search', { searchTerm: htmlEscape(this.args.searchTerm) }))
      },
      not_all_filter: {
        icon: '/a/assets/images/empty-states/agent-skill-empty.svg',
        message: this.intl.t('fs.assignment_policies.manage_skills.agent_skills_list_empty_state.filter')
      }
    };

    return states[this.currentState];
  }

  get showAssociateButton() {
    return this.isAllFilter && !this.isSearching;
  }
}

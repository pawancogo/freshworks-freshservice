import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class AdminManageSkillsTableComponentsSkillCountCellComponent extends Component {

  @tracked tableApis = this.args.options.config;

  @action
  handleClick() {
    this.tableApis?.onAgentSkillClick?.(this.args.row);
  }
} 
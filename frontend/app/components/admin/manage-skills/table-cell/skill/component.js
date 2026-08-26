import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class AdminManageSkillsTableCellSkillComponent extends Component {
    @service manageSkills;
    tableApis = this.args.options.config;
    get intent() {
        return this.args.row.intent;
    }

    get entities() {
        return this.args.row.entities;
    }

    get isAssociatedBySystem() {
        return this.args.row.associated_by_system;
    }
}

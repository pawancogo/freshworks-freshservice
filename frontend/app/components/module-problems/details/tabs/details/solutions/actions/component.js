import Component from '@glimmer/component';

export default class ModuleProblemsDetailsTabsDetailsSolutionsActionsComponent extends Component {
    get canShowEditBtn() {
        return !this.args.isExternalSolution && this.args.permissions.solutions.edit;
    }
}

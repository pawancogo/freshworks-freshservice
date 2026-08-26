import Component from '@glimmer/component';

export default class ModuleProblemsDetailsTabsDetailsSolutionsCardComponent extends Component {

	get attachments() {
		return this.args.solution.attachments;
	}

	get isExternalSolution() {
		return this.args.solution.url;
	}
}

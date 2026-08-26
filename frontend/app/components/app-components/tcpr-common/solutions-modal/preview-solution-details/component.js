import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class SolutionsModalPreviewSolutionDetailsComponent extends Component {
	@service flashMessages;
	@service intl;
	@service store;

	get selectedSolution() {
		return this.args.selectedSolution;
	}

	get isExternalArticle() {
		return this.selectedSolution.is_external;
	}

	get solutionData() {
		return this.args.selectedSolutionData;
	}

	get attachments() {
		return this.solutionData.attachments.toArray();
	}

	get cloudFiles() {
		return this.solutionData.cloudFiles.toArray();
	}
}

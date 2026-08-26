import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class SolutionsModalRightPaneComponent extends Component {
	get selectedSolution() {
		return this.args.selectedSolution;
	}

	get showInsertLink(){
		if(!this.selectedSolution) return false;
		return this.args.isInsertURLFeatureSupported && this.selectedSolution.is_published && this.selectedSolution.is_folder_visible;
	}

	get isExternalArticle(){
		return this.selectedSolution && this.selectedSolution.is_external;
	}

	get showInsertContent(){
		return this.selectedSolution && !this.isExternalArticle;
	}

	get isMLSuggestedSolution() {
		return this.selectedSolution.isMLSuggested;
	}

	@action
	insertURL(solution) {
		this.args.insertURL(solution, this.isMLSuggestedSolution);
	}

	@action
	insertContent(solution) {
		this.args.insertContent(solution, this.isMLSuggestedSolution);
	}
}

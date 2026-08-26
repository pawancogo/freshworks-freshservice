import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class SolutionsModalSolutionsListComponent extends Component {

	get cardRole() {
		return this.args.isQuickPreviewEnabled ? 'button' : 'article';
	}

	isCardActive(solutionId) {
		return this.args.isQuickPreviewEnabled && this.args.activeSolutionId === solutionId;
	}

	@action
	shouldDisableTooltip(solution) {
		return this.args.isQuickPreviewEnabled || !solution?.description_text;
	}

	@action
	getCardClass(solution) {
		const cardClass = `solution-card-wrapper ${this.args.customClass||''}`;
		return `${cardClass} ${this.isCardActive(solution.id) ? 'active' : ''}`;
	}

	@action
	handleCardClick(solution) {
		if (this.args.isQuickPreviewEnabled && this.args.onSolutionClick) {
			this.args.onSolutionClick(solution);
		}
	}

	@action
	handleKeyDown(solution, event) {
		if (!this.args.isQuickPreviewEnabled) return;

		if (event.key === 'Enter' || event.code === 'Space') {
			event.preventDefault();
			this.args.onSolutionClick(solution);
		}
	}

	@action
	onInsertContent(solution, event) {
		event.stopPropagation();
		this.args.insertContent(solution, solution.isMLSuggested);
	}

	@action
	onInsertURL(solution, event) {
		event.stopPropagation();
		this.args.insertURL(solution, solution.isMLSuggested);
	}
}


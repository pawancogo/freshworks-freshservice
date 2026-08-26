import Component from '@glimmer/component';

import { A } from '@ember/array';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

import { SOLUTIONS_CONFIG } from 'freshservice/constants/problems/common';
import { getProblemSolutionsByType } from 'freshservice/utils/modules/problem';
import { getMoreActionsConfig } from 'freshservice/utils/tcpr/common';
import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config'

export default class ModuleProblemsDetailsQuickActionsComponent extends Component {
	@service currentAccount;
	moduleConfig = MODULE_CONFIG;
	solutionFields = SOLUTIONS_CONFIG;

	prevItemKey = 'fs.common.modules.quick_actions.adjacent_items.prev_problem';
	nextItemKey = 'fs.common.modules.quick_actions.adjacent_items.next_problem';

	get canShowMoreActions() {
		return Object.values(this.moreConfig).includes(true);
	}

	get moreConfig() {
		return getMoreActionsConfig({
			permissions: this.args.permissions,
			isMultiWsMode: this.currentAccount.isMultiWorkspaceMode,
			canViewTimeEntries: this.args.canViewTimeEntries,
			isDeletedEntity: this.args.isDeletedProblem,
			isClosedEntity: this.args.isClosedProblem
		});
	}

	get problemArticles() {
		return this.args.model.articles;
	}

	get renderAdjacentItemsComponent() {
		return !this.args.isDeletedProblem;
	}

	@action
	getSolutionBtnConfig({ articleTypeId, addText, editText }) {
		const solutionArray = getProblemSolutionsByType(articleTypeId, this.problemArticles);

		if(solutionArray.length) {
			const hasNonExternalArticles = A(solutionArray).filterBy('url', null);
			const shouldDisable = !(this.args.permissions.solutions.edit && hasNonExternalArticles.length);
			return {
				isDisabled: shouldDisable,
				dropdownText: editText,
				disabledTooltip: !this.args.permissions.solutions.edit ? 'fs.errors.invalid_privilege' : 'fs.problems.details.solution.cannot_edit_external'
			}
		} else {
			return {
				isDisabled: !this.args.permissions.solutions.show,
				dropdownText: addText,
				disabledTooltip: 'fs.errors.invalid_privilege'
			}
		}
	}

	@action
	triggerSolutionAction(fieldName) {
		this.args.switchTab('details');
		let actionTriggerBtn = document.querySelector(`.${fieldName}-action-trigger-btn`);
		actionTriggerBtn?.click();
	}

	@action
	navigateProblem(navigateToId) {
		this.args.reRouteModel(navigateToId);
	}
}

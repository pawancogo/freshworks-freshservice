import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';

import { GOALS } from 'freshservice/constants/recommended-features';

export default class GoalSelectComponent extends Component {
	@service intl;
	@service router;

	get listOfGoals() {
		return GOALS.map(goal => {
			let translationKey = `fs.recommended_features.goals.${goal}.goal_text`;
			let goalText = this.intl.t(translationKey);
			return {
				goal,
				goalText
			};
		});
	}

	get selectedGoalText() {
		let selectedGoal = this.args.selectedGoal;
		return this.intl.t(`fs.recommended_features.goals.${selectedGoal}.goal_text`);
	}

	@action 
	onGoalChange(dropdown, queryParams) {
		dropdown.actions.close();
		this.router.transitionTo({queryParams});
	}
}
import Component from '@glimmer/component';
import { isEqual } from '@ember/utils';
import { inject as service } from '@ember/service';

const HIGHER_PLAN_NAME = 'Enterprise Plan';
export default class MSTeamsSupportChannel extends Component {
	@service intl;

	isHigherPlan = isEqual(this.args.fromPlanName, HIGHER_PLAN_NAME);

	get planTagText() {
		return this.intl.t(`fs.msteams.additional_configs.${this.isHigherPlan ? 'only_on_plan': 'start_from_plan'}`);
	}
}
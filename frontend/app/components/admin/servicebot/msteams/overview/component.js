import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING,
	TEAMS_PLAN_DISTINCT_FEATURE_MAPPING, TEAMS_MODULE_PREFIX } from 'freshservice/constants/admin/servicebot/msteams';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { PLAN_ORDER_ARR } from 'freshservice/constants/admin/servicebot/common';

export default class MsteamsOverviewComponent extends Component {
	appConstants = {
		planCumulativeFeatureMapping: TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING,
		planDistinctFeatureMapping: TEAMS_PLAN_DISTINCT_FEATURE_MAPPING,
		modulePrefix: TEAMS_MODULE_PREFIX
	}

	get articleLink() {
		return window.Kbase.fetchLink('occassional_agent', ['license']);
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get appPlanOrder() {
		return PLAN_ORDER_ARR;
	}

	@service currentAccount;
	@service intl;

	@tracked isMspMode = !this.args.model.virtual_agent_with_esm && this.currentAccount.hasFeature('msp_plugin');

	get mspNote () {
		return this.isMspMode ? `<li class='info-list-item'>${this.intl.t('fs.msteams.msp_note')}</li>`: '';
	}
}

import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { capitalize } from '@ember/string';
import { SLACK_PLAN_CUMULATIVE_FEATURE_MAPPING,
	SLACK_PLAN_DISTINCT_FEATURE_MAPPING, SLACK_MODULE_PREFIX } from 'freshservice/constants/admin/servicebot/slack';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { PLAN_ORDER_ARR } from 'freshservice/constants/admin/servicebot/common';
export default class SlackOverviewComponent extends Component {
	@service currentAccount;
	@service intl;

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get appPlanOrder() {
		return PLAN_ORDER_ARR;
	}

	appConstants = {
		planCumulativeFeatureMapping: SLACK_PLAN_CUMULATIVE_FEATURE_MAPPING,
		planDistinctFeatureMapping: SLACK_PLAN_DISTINCT_FEATURE_MAPPING,
		modulePrefix: SLACK_MODULE_PREFIX
	}

	virtualAgent = capitalize(
			this.intl.t(
				`fs.servicebot.${
					this.currentAccount.hasTempFeature('mee_legacy_va_migrate')
						? 'freddy_ai_agent'
						: 'virtual_agent'
				}`
			)
		);
	isMspMode = !this.args.model.virtual_agent_with_esm && this.currentAccount.hasFeature('msp_plugin');

	get mspNote () {
		return this.isMspMode ? `<li class='info-list-item'>${this.intl.t('fs.slack.msp_note')}</li>`: '';
	}

	get infoTextKey() {
		return "fs.slack.important_info_text_for_multi_ws";
	}

	get multiWorkspaceNote(){
		return `<li class='info-list-item'>${this.intl.t('fs.slack.multi_workspace_note', {virtualAgent: this.virtualAgent})}</li>`;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get formattedInfoText() {
		return this.intl.t(this.infoTextKey, {
			mspNote: this.mspNote,
			multiWorkspaceNote: this.multiWorkspaceNote
		});
	}
}

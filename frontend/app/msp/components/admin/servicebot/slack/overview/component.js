import { inject as service } from '@ember/service';
import SlackOverviewComponent from 'freshservice/components/admin/servicebot/slack/overview/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MSPSlackOverviewComponent extends SlackOverviewComponent {
	@service intl;

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get appPlanOrder() {
		return ['Core'];
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get formattedInfoText() {
		return this.intl.t(this.infoTextKey, {
			articleLink: window.Kbase.fetchLink('occassional_agent', ['license'])
		});
	}
}

import ServicebotSettingsPageComponent from 'freshservice/components/admin/servicebot/settings-page/component';
import { APP_TYPE as SLACK_APP_TYPE } from 'freshservice/constants/admin/servicebot/slack';
import { APP_TYPE as MS_TEAMS_APP_TYPE } from 'freshservice/constants/admin/servicebot/msteams';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { MSP_SLACK_FEATURES_RENDER_ORDER, MSP_SLACK_SCREENSHOTS } from 'freshservice/msp/constants/admin/servicebot/slack';
import { MSP_MS_TEAMS_FEATURES_RENDER_ORDER, MSP_MS_TEAMS_SCREENSHOTS } from 'freshservice/msp/constants/admin/servicebot/msteams';
export default class MspServicebotSettingsPageComponent extends ServicebotSettingsPageComponent {

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get deleteAPI() {
		if (this.args.appName === MS_TEAMS_APP_TYPE) {
			return `${this.appConstants.deleteAPI}?tenant_id=${this.args.model.id}`;
		}
		return this.appConstants.deleteAPI;
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get appFeaturesRenderOrder() {
		return {
			[SLACK_APP_TYPE]: MSP_SLACK_FEATURES_RENDER_ORDER,
			[MS_TEAMS_APP_TYPE]: MSP_MS_TEAMS_FEATURES_RENDER_ORDER
		};
	}
	@extendForMSP(EXTENSION_TYPE.CHILD)
	get appScreenshots() {
		return {
			[SLACK_APP_TYPE]: MSP_SLACK_SCREENSHOTS,
			[MS_TEAMS_APP_TYPE]: MSP_MS_TEAMS_SCREENSHOTS
		};
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get showEmptyFeaturesList() {
		return true;
	}
}

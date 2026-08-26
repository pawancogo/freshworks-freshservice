import MsteamsOverviewComponent from 'freshservice/components/admin/servicebot/msteams/overview/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { PLAN_NAME } from 'freshservice/constants/admin/servicebot/app_constants';

export default class MSPMsteamsOverviewComponent extends MsteamsOverviewComponent {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	get appPlanOrder() {
		return [PLAN_NAME.Core];
	}
}

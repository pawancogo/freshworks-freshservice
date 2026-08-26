import AdminServicebotSlackNotificationsModalComponent from 'freshservice/components/admin/servicebot/slack/additional-configs/notifications/notifications-content/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { inject as service } from '@ember/service';

export default class MSPAdminServicebotSlackNotificationsModalComponent extends AdminServicebotSlackNotificationsModalComponent {
	@service currentAccount;

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get notificationConfigUrl() {
		return `slack?workspace_id=${this.currentAccount.currentWorkspaceId}`
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get showTriggersForApprovers() {
		return false;
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
    get showSimplifiedSlackFormOption() {
		return false;
	}
}
import { inject as service } from '@ember/service';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { AGENT_NOTIFICATIONS, REQUESTER_NOTIFICATIONS } from 'freshservice/constants/admin/servicebot/msteams';
import AdminServicebotMsteamsNotificationsModalComponent from 'freshservice/components/admin/servicebot/msteams/notifications-modal/component';
import { MSP_MS_TEAMS_EXCLUDE_FEATURES } from 'freshservice/msp/constants/admin/servicebot/msteams';

export default class MSPAdminServicebotMsteamsNotificationsModalComponent extends AdminServicebotMsteamsNotificationsModalComponent {
	@service currentAccount;
	@service currentUser;

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get notificationConfigUrl() {
		return `msteams?workspace_id=${this.currentAccount.currentWorkspaceId}`;
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get agentNotifications() {
		const features = MSP_MS_TEAMS_EXCLUDE_FEATURES(this.currentAccount, this.currentUser);
		const gatedNotifications = ['service_request', 'agent_change_approval'];
		return AGENT_NOTIFICATIONS(this.intl)?.filter(notification => {
			if (gatedNotifications.includes(notification.name)) {
				return !!features?.agent[notification.name]?.hasAbility;
			}
			return true;
		});
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get requestBodyForUpdateNotifications() {
		const id = this.modelData?.id;
		return {
			configs: this.configs,
			tenant_id: id
		}
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get requesterNotifications() {
		const features = MSP_MS_TEAMS_EXCLUDE_FEATURES(this.currentAccount, this.currentUser);
		const gatedNotifications = ['requester_service_request_approval', 'requester_change_approval'];

		return REQUESTER_NOTIFICATIONS(this.intl)?.filter(notification => {
			if (gatedNotifications.includes(notification.name)) {
				return !!features?.requester[notification.name]?.hasAbility;
			}
			return true;
		});
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get hideBRToggle() {
		return true;
	}
}


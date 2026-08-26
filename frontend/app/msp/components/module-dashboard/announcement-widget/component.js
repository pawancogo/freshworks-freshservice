import { tracked } from '@glimmer/tracking';

import AnnouncementWidget from 'freshservice/components/module-dashboard/announcement-widget/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class MSPAnnouncementWidget extends AnnouncementWidget {
	@tracked announcementIncludeFields = 'user,group,agent_group';

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get canCreateAnnouncement() {
		if(this.currentAccount.hasTempFeature('msp_client_acl')) {
			return this.currentUser.hasAbilities(['create_announcements'], GLOBAL_WORKSPACE_DISPLAY_ID);
		}
		return super.canCreateAnnouncement;
	}
}

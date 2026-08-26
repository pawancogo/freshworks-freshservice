import FreddyConfigState from 'freshservice/Class/freddy/config-state';
import { isStudioAgentDeployedOnSupportPortal } from 'freshservice/utils/freddy-configs/conversational-support-checks';

export default class FreddyConfigsSupportPortalAdditionalConfigComponent extends FreddyConfigState {
	get showStudioConflictMessage() {
		return isStudioAgentDeployedOnSupportPortal(this.freddyConfigsData?.apiData);
	}
}

import Conversation from 'freshservice/services/conversation';
import extendForMSP, {
	EXTENSION_TYPE,
} from 'freshservice/decorators/extend-for-msp';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class MSPConversation extends Conversation {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	get canShowCannedResponses() {
		return this.currentAccount.hasTempFeature('msp_canned_resp_ui_v2');
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	isEmailConfigApplicable = (emailConfig, ticketWorkspaceId) => {
		return (
			emailConfig.active === true &&
			(emailConfig.workspaceId === ticketWorkspaceId ||
				emailConfig.workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID)
		);
	};

	// preProcessEmailConfigs: prioritize configs where workspace_id matches ticketWorkspaceId
	@extendForMSP(EXTENSION_TYPE.CHILD)
	preProcessEmailConfigs = (emailConfigs = [], ticketWorkspaceId) => {
		return emailConfigs.sort(
			(a, b) =>
				(b.workspaceId === ticketWorkspaceId) -
				(a.workspaceId === ticketWorkspaceId)
		);
	};
}

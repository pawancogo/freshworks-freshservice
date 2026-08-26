import SolutionsService from 'freshservice/services/solutions';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { inject as service } from '@ember/service';

export default class MSPSolutionsService extends SolutionsService {
	@service currentAccount;

	buildWorkspaceScopedArticle(wsId) {
		const article = this.model;
		return {
			workspaceId: wsId,
			constructor: { modelName: article.constructor.modelName },
			get groupId() { return article.groupId; },
			get userId() { return article.userId; }
		};
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get hasEditPrivilege() {
		if (this.currentAccount.hasTempFeature('msp_client_acl')) {
			const applicableWsIds = this.model.folder.get('applicableToWorkspaceIds');
			return applicableWsIds.every(wsId =>
				this.currentUser.hasScopedAbilities(['publish_solution'], this.buildWorkspaceScopedArticle(wsId))
			);
		}
		return super.hasEditPrivilege;
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get hasDeletePrivilege() {
		if (this.currentAccount.hasTempFeature('msp_client_acl')) {
			const applicableWsIds = this.model.folder.get('applicableToWorkspaceIds');
			return applicableWsIds.every(wsId =>
				this.currentUser.hasScopedAbilities(['delete_solution'], this.buildWorkspaceScopedArticle(wsId))
			);
		}
		return super.hasDeletePrivilege;
	}
}

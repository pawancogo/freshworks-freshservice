import { tracked } from "@glimmer/tracking";
import { reads } from 'macro-decorators';

import FolderMeta from 'freshservice/components/module-solutions/article-table/table-header/folder-meta/component';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { FOLDER_VISIBILITY_KEY_VALUE_PAIRS } from 'freshservice/constants/solutions/folder';
import { META_DATA, META_DATA_KEYS_WITH_FOLDER_HIERARCHY, META_DATA_KEYS_WITHOUT_FOLDER_HIERARCHY } from 'freshservice/msp/constants/solutions/article';

const VISIBILITY_FIELDS = ['5', '6'];
const VISIBILITY_FIELDS_MAPPING = {
	5: 'groupIds',
	6: 'requesterGroupIds'
};

export default class MSPFolderMeta extends FolderMeta {
	@tracked isExpanded = false;
	@tracked ignoreWorkspaceNameInGroups = true;
	@reads('args.meta.articles_count') articlesCount;
	@reads('args.meta.folders_count') foldersCount;

	get isApplicableToAllArticlesSelected() {
		return this.folder.applicableToWorkspaceIds?.some(id => +id === GLOBAL_WORKSPACE_DISPLAY_ID);
	}

	get applicableToClientsCount() {
		return this.folder.applicableToWorkspaceIds?.length;
	}

	get showApplicableToLabelOnly() {
		return this.isApplicableToAllArticlesSelected || this.applicableToClientsCount === 0;
	}

	get applicableToValue() {
		return `${this.applicableToClientsCount} ${this.intl.t(`fs.common.client${this.applicableToClientsCount !== 1  ? 's' : ''}`)}`;
	}

	get arrMetaData() {
		const metaDataKeys = this.currentAccount.isSolutionFolderHierarchyAllowed ? META_DATA_KEYS_WITH_FOLDER_HIERARCHY : META_DATA_KEYS_WITHOUT_FOLDER_HIERARCHY;
		return metaDataKeys.map(key => {
			const { labelKeyPath, tId, valueKeyPath } = META_DATA[key];
			const label = key === 'VISIBILITY' || key === 'MANAGED_BY' ? `${this.intl.t(labelKeyPath)}:` : this.intl.t(labelKeyPath);
			return {
				lbl: label,
				val: this[valueKeyPath],
				tId
			};
		});
	}

	get folderVisibility() {
			let visibilityKey;
			if (VISIBILITY_FIELDS.includes(this.folder.visibility)) {
				visibilityKey = VISIBILITY_FIELDS_MAPPING[this.folder.visibility];
				if(visibilityKey !== VISIBILITY_FIELDS_MAPPING[6]) { // if not requester group
					return this.folder[visibilityKey].map(obj => obj.name).join(', ');
				}
				return this.folder[visibilityKey].map(obj => {
					const groupName = obj.name || obj.value;
					const workspaceId = obj.workspace_id || obj.workspace?.id;
					if(!workspaceId || +workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) {
						return groupName;
					}
					const workspace = this.store.peekRecord('workspace', workspaceId);
					return `${groupName} (${workspace.name})`;
				})
				.join(', ');
			}
			visibilityKey = FOLDER_VISIBILITY_KEY_VALUE_PAIRS[this.folder.visibility];
			return visibilityKey && this.intl.t(visibilityKey);
		}
}

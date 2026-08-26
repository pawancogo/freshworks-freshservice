import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { getFilteredPortalOptions } from 'freshservice/utils/modules/solution-article/common';

// constans
import { GLOBAL_WORKSPACE_TEMPLATE_TYPE } from 'freshservice/constants/workspace/common';
import { FOLDER_VISIBILITY_KEY_VALUE_PAIRS } from 'freshservice/constants/solutions/folder';

const VISIBILITY_FIELDS = ['4', '5', '6'];
const VISIBILITY_FIELDS_MAPPING = {
	4: 'departmentIds',
	5: 'groupIds',
	6: 'requesterGroupIds'
};

// agent specific workspaces - visibility option Id; model is 'workspaceIds'
const AGENT_SPECIFIC_WS_VISIBILITY = '7';

export default class ArticleTableHeaderFolderMeta extends Component {
	@service currentAccount;
	@service intl;
	@service solutions;
	@service store;

	get showPortalErrorBanner() {
		return this.isItsmMultiportalEnabled && this.folder.portalAccessMode === 'specific' && this.args.workspaceListItems?.length > 0 && this.filteredPortalOptions.length === 0 && !this.isMspAccount;
	}

	get folder() {
		return this.args.folder;
	}

	get isItsmMultiportalEnabled() {
		return this.currentAccount.hasFeature('multiple_portals_itsm') && this.currentAccount.hasTempFeature('esm_multiple_portals_itsm');
	}

	get isMspAccount() {
		return this.currentAccount.msp || this.currentAccount.hasFeature('msp_plugin');
	}

	get showPortals() {
		return this.isItsmMultiportalEnabled && this.currentAccount.hasMultiplePortals && !this.isMspAccount;
	}

	get showPortalsCount() {
		return this.filteredPortalOptions.length > 0;
	}

	get arrMetaData() {
		let metaData = [
			// Folders count
			{ lbl: this.intl.t('fs.common.folders'),
				val: this.args.meta.folders_count,
				tId: 'folders-count' },

			// Articles count
			{ lbl: this.intl.t('fs.common.articles'),
				val: this.args.meta.articles_count,
				tId: 'articles-count' },

			// Visibility Info
			{ lbl: `${this.intl.t('fs.solutions.folder.form.visibility_label')}:`,
				val: this.folderVisibility,
				tId: 'visibility' },

			// Managed By Info
			{ lbl: `${this.intl.t('fs.common.managed_by')}:`,
				val: this.managedByGroupsNames,
				tId: 'managed-by' }
		];
		if (this.showPortals) {
			metaData.push({
				lbl: `${this.intl.t('fs.solutions.folder.portal.visible_on')}:`,
				val: this.filteredPortalOptions.length,
				tId: 'portals'
			});
		}
		return metaData;
	}

	get managedByGroupsNames() {
		let managedBy;
		if (this.folder.manageByGroupIds.length) {
			managedBy = this.folder.manageByGroupIds.map(group => group.name).join(', ');
		} else {
			managedBy = this.intl.t('fs.common.all_groups');
		}

		if (!this.ignoreWorkspaceNameInGroups && this.currentAccount.isMultiWorkspaceMode) {
			const workspace = this.folder.get('category').get('workspace');
			if (workspace.get('templateType') !== GLOBAL_WORKSPACE_TEMPLATE_TYPE) {
				return `${managedBy} ${this.intl.t('fs.common.groups_in_workspace', { workspace_name: workspace.get('name') })}`;
			}
		}

		return managedBy;
	}

	get folderVisibility() {
		let visibilityKey;

		if (VISIBILITY_FIELDS.includes(this.folder.visibility)) {

			visibilityKey = VISIBILITY_FIELDS_MAPPING[this.folder.visibility];
			return this.folder[visibilityKey].map(obj => obj.name).join(', ');

		} else if (this.folder.visibility === AGENT_SPECIFIC_WS_VISIBILITY) {

			const workspaces = this.store.peekAll('workspace');
			let workspaceNames = this.folder.workspaceIds.map(id => workspaces.findBy('id', String(id)).name);
			// replace last ',' with 'and'
			let workspaceNamesLocale = workspaceNames.join(', ').replace(/,(?!.*,)/gmi, ` ${this.intl.t('fs.common.and')}`);
			return this.intl.t('fs.common.agent_in_specific_workspaces', { workspaces: workspaceNamesLocale });

		} else {

			visibilityKey = FOLDER_VISIBILITY_KEY_VALUE_PAIRS[this.folder.visibility];
			return visibilityKey && this.intl.t(visibilityKey);

		}
	}

	get filteredPortalOptions() {
		return getFilteredPortalOptions({ 
			folderModel: this.folder, 
			workspaceListItems: this.args.workspaceListItems || [], 
			store: this.store, 
			applyFolderFilters: this.folder.portalAccessMode === 'specific' 
		});
	}
}

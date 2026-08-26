import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { MODULE_URLS } from 'freshservice/utils/common';

import {
	NEW_RELEASE_FIELDS_MAP,
	RELEASE_DEFAULT_SELECTED_OPTIONS
} from 'freshservice/constants/releases/new-release';

import { MODULE_CONFIG } from 'freshservice/constants/releases/module-config';
import { NEW_RELEASE_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/release';

export default class ModuleReleasesNewComponent extends Component {
	moduleConfig = {
		module: MODULE_CONFIG.module,
		defaultSelectedOptions: RELEASE_DEFAULT_SELECTED_OPTIONS,
		listView: 'releases.view',
		detailsView: 'releases.show',
		fieldsMap: 	NEW_RELEASE_FIELDS_MAP,
		fieldConfig: NEW_RELEASE_FIELD_CONFIG,
		filterWorkspaceChoices: this.currentAccount.isMultiWorkspaceMode,
		workspacesToShow: this.currentUser.getPrivilegedWorkspaces('create_releases').map(ws => +(ws.id)),
		uniqueId: 'create-new-release',
		enableTemplate: false,
		allowRenderLikeSIC: false,
		userHasViewPrivilege: this.currentUser.hasAbility('view_releases'),
		hasEmberListEnabled: true,
		hasEmberShowEnabled: true,
		formTitle: 'fs.releases.new_release'
	};

	@service currentAccount;
	@service currentUser;
	@service intl;
	@service('releases') releasesService;

	get breadcrumbs() {
		return  [
			{
			  title: this.intl.t("fs.modules.releases"),
			  testId: 'module-releases-title',
			  linkToPjax: {
				transitionTo: {
				  name: "releases.view.index",
				},
			  },
			},
			{
				title: this.intl.t("fs.common.breadcrumbs.release"),
				testId: 'module-releases-new-title'
			}
		];
	}

}

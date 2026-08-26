import Component from '@glimmer/component';

import { inject as service } from '@ember/service';

import {
	NEW_PROBLEM_FIELDS_MAP,
	PROBLEM_DEFAULT_SELECTED_OPTIONS
} from 'freshservice/constants/problems/new-problem';
import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';
import { NEW_PROBLEM_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/problem';

export default class ModuleProblemsNewComponent extends Component {
	moduleConfig = {
		module: MODULE_CONFIG.module,
		defaultSelectedOptions: PROBLEM_DEFAULT_SELECTED_OPTIONS(this.moment),
		listView: 'problems.view',
		detailsView: 'problems.show',
		fieldsMap: NEW_PROBLEM_FIELDS_MAP,
		fieldConfig: NEW_PROBLEM_FIELD_CONFIG(this.moment, this.currentAccount),
		filterWorkspaceChoices: this.currentAccount.isMultiWorkspaceMode,
		workspacesToShow: this.currentUser.getPrivilegedWorkspaces('create_problems').map(ws => +(ws.id)),
		uniqueId: 'create-new-problem',
		enableTemplate: false,
		allowRenderLikeSIC: false,
		userHasViewPrivilege: this.currentUser.hasAbility('view_problems'),
		hasEmberListEnabled: true,
		hasEmberShowEnabled: true,
		formTitle: 'fs.problems.new_problem'
	};

	@service currentAccount;
	@service currentUser;
	@service moment;
	@service intl;
	@service('problems') problemsService;

	get breadcrumbs() {
		return  [
			{
			  title: this.intl.t("fs.modules.problems"),
			  testId: 'module-problems-title',
			  linkToPjax: {
				transitionTo: {
				  name: "problems.view.index",
				},
			  },
			},
			{
				title: this.intl.t("fs.common.breadcrumbs.problem"),
				testId: 'module-problems-new-title'
			}
		];
	}

}

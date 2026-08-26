import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { A as emberArray } from '@ember/array';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';

import ENV from 'freshservice/config/environment';
import { ADMIN_ROUTE } from 'freshservice/constants/rails-route';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class AdminModuleWorkspacesListComponent extends Component {
	@service store;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;
	@service intl;
	@service fetch;
	@service workspaces;

	@tracked primaryWorkspaceName;

	primaryWorkspace;
	prevPrimaryWorkspace;
	maxWorkspacesLimit = this.currentAccount.maxWorkspacesLimit;
	globalSettingsRoute = `${ENV.workspacePath}${GLOBAL_WORKSPACE_DISPLAY_ID}${ADMIN_ROUTE}`;
	hasDataMigrationTool = this.currentAccount.hasTempFeature('ws_data_migration');

	constructor() {
		super(...arguments);
		this.createWorkspaceEventListener();
		this.getAllCreatedWorkspaces.perform();
	}

	get breadcrumbs() {
		return [{
			title: this.intl.t("fs.workspaces.manage_workspaces"),
			testId: 'manage-workspaces'
		}]
	}

	get hasSandbox(){
		return this.currentAccount.hasSandbox;
	}

	get isSandbox(){
		return this.currentAccount.isSandbox;
	}

	get maxWorkspacesLimitReached() {
		return (this.allWorkspacesLength >= this.maxWorkspacesLimit);
	}

	get allWorkspacesLength() {
		return this.workspaces.allWorkspaces.length;
	}

	get allCreatedWorkspaces() {
		const workspaceModel = emberArray(this.workspaces.allWorkspaces);
		return workspaceModel;
	}

	get tooltipForDisabledCreateWS() {
		if (this.maxWorkspacesLimitReached) {
      return this.intl.t(`fs.workspaces.max_workspaces_limit_reached`, { count: this.currentAccount.maxWorkspacesLimit });
		}

		if (this.currentAccount.isSingleWsMode && this.hasSandbox) {
      return this.intl.t('fs.workspaces.sandbox.prod_create');
		}

		if (this.isSandbox) {
			return this.intl.t('fs.workspaces.sandbox.sb_create');
		}

		return false;
	}

	@(task(function* () {
		try {
			yield this.fetch.request('workspaces?include_managers=true&per_page=100', { method: 'GET' }).then((response) => {
				this.store.pushPayload({'workspaces': response.workspaces});
			});
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) getAllCreatedWorkspaces;

	workspaceCreateEventHandler = (data) => {
		this.store.pushPayload({'workspaces': data.detail});
	}

	createWorkspaceEventListener(){
		// whenever a new workspace is created from switcher, listen to those event 'workspaceCreated' to update the page
		document.removeEventListener('workspaceCreated', this.workspaceCreateEventHandler);
		document.addEventListener('workspaceCreated', this.workspaceCreateEventHandler);
	}


	willDestroy() {
		super.willDestroy(...arguments);
		document.removeEventListener('workspaceCreated', this.workspaceCreateEventHandler);
	}
}

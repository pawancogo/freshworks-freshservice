import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import EmberObject, { action, computed, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { notEmpty } from 'macro-decorators';

import autoImportHighchart from 'freshservice/utils/dynamic-auto-imports/highchart';

// constants
const MANAGED = 'managed';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { openUrl } from 'freshservice/utils/common';

export default class Details extends Component {

	@service store;
	@service fetch;
	@service router;
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service intl;

	refreshLicense = false;
	loadDataTask = null
	moveWorkspaceModel = EmberObject.create({ workspaceId: '' });

	@tracked model = null
	@tracked isBannerHovered = null;
	@tracked descriptionLimit = 100;
	@tracked descriptionElipsis = true;
	@tracked singleDeleteToggle = false;
	@tracked moveSoftwareToggle = false;
	@tracked summaryDetails = null;
	@tracked isHighchartsImported = false;
	@tracked showLicenseMetricFullView = false;
	@tracked toggleModal = false;

	@notEmpty('model.sam.additionalData.graph_data') isGraphDataAvailable;

	constructor() {
		super(...arguments);
		this.loadDataTask = this.loadModelData.perform();
		// dynamic import of highcharts
		autoImportHighchart().then(() => this.isHighchartsImported = true);

	}

	get showLicensesTab() {
		return (this.isManaged && this.hasContractFeature && this.viewContractPermission);
	}

	get showEnableInsight() {
		return (this.isManaged && this.manageAssetPermission && this.productDirectoryIntegration);
	}

	get showBanner() {
		return this.isBannerHovered && !this.hasContractFeature;
	}

	@computed('loadModelData.lastPerformed.isFinished')
	get workspaceId() {
		return this.sam?.workspaceId;
	}

	get viewContractPermission() {
		return this.currentUser.hasAbility('view_contracts');
	}

	get deletePermission() {
		return this.currentUser.hasAbility('delete_ci', this.workspaceId);
	}

	get manageAssetPermission() {
		return this.currentUser.hasAbility('manage_ci', this.workspaceId);
	}

	get viewAssetPermission() {
		return this.currentUser.hasAbility('view_ci');
	}

	get adminPermission() {
		return this.currentUser.hasAbility('admin_tasks');
	}

	get productDirectoryIntegration() {
		return this.currentAccount.hasAnyFeature('saas_app_management', 'saas_app_management_trial');
	}

	get tabQueryParam() {
		return this.router.currentRoute.parent.params.sam_id;
	}

	get showSoftwareDetails() {
		let isSoftwareDetailsAllowed = this.viewAssetPermission && !this.currentAccount.subscription.non_asset_plan;
		return isSoftwareDetailsAllowed;
	}

	get showinstallaitonsTab() {
		return this.model && (this.model.sam.applicationType !== 'saas' || this.model.sam.installationCount != 0);
	}

	get showAppDataVisualisation() {
		return this.model && (this.model.sam.applicationType === 'saas' && this.isGraphDataAvailable );
	}

	get showUsageOverview() {
		return this.model && this.model.sam.applicationType === 'saas';
	}

	get isManaged() {
		return this.model && (this.model.sam.status === MANAGED);
	}

	get showContractOverview() {
		return this.isManaged && this.hasContractFeature && this.viewContractPermission;
	}

	get noOverviewData() {
		return !this.showContractOverview && !this.showAppDataVisualisation  && !this.showUsageOverview;
	}

	get sam() {
		return this.model && this.model.sam;
	}

	get showIntegrationBanner() {
		return this.model && this.model.sam.directIntegrationName;
	}

	get integrationName(){
		return this.model.sam.directIntegrationName;
	}

	get canMoveWorkspace() {
		return this.manageAssetPermission && this.currentAccount.isMultiWorkspaceMode;
	}

	get workspaces(){
		return this.currentUser.getPrivilegedWorkspaces('manage_ci').filter(ws => +ws.id !== this.workspaceId);
	}

	get breadcrumbs() {
		let finalBc =  [
			{
				title: this.intl.t("fs.applications.list.software"),
				testId: "software-details-tilte",
				linkToPjax: {
					transitionTo: {
						name: "sam"
					}
				}
			}
		];
		if (this.showSoftwareDetails && this.sam) {
			finalBc.push({
				title: this.sam.name,
				testId: "software-name"
			});
		}
		return finalBc;
	}

	getsSummaryDetails() {
		if(this.model) {
			this.model.sam.getSummaryDetails().then((data) => {
				this.summaryDetails = data;
			});
		}
	}

	loadSoftwareDirectoryDetails(sam) {
		let loadedSoftwareIds = sam.store
			.peekAll('software')
			.map(a => parseInt(a.id));

		let payload = {
			'directory_ref_ids[]': sam.directoryRefId
		}

		if( sam.directoryRefId && loadedSoftwareIds.indexOf(sam.directoryRefId) == -1) {
			return this.store.query('software', payload)
		}
	}

	get hasContractFeature() {
		return this.currentAccount.hasFeature('contract');
	}

	@(task(function* (refreshSummary = true) {
		let model = {}

		yield this.store.findRecord('sam', this.router.currentRoute.parent.params.sam_id)
		.then((result) => {
			model.sam = result;
		})
		.catch(({errors}) => {
			if(errors && errors.length) {
				let errorMessage = errors[0].status == HTTP_STATUS_CODES.NotFound
					? this.intl.t('fs.errors.generic_error')
					: this.intl.t('fs.errors.something_went_wrong');

				this.flashMessages.danger(errorMessage);
				this.router.transitionTo('sam.index');
				this.loadDataTask.cancel();
			}
		});

		// Feature Flag for SaaS, Fetching directory items only when flag is enabled
		if (model.sam && this.productDirectoryIntegration) {
			yield this.loadSoftwareDirectoryDetails(model.sam);
		}

		this.model = model;

		if (this.showSoftwareDetails && refreshSummary) {
			this.getsSummaryDetails();
		}

	})) loadModelData;

	@task(function* (moveWorkspaceModel) {
		this.moveSoftwareToggle = false;
		yield this.fetch.request(`applications/${this.model.sam.id}/move_workspace`, {
			method: 'PUT',
			body: { workspace_id: parseInt(moveWorkspaceModel.workspaceId) }
		}).then((res) => {
			set(this.moveWorkspaceModel, 'workspaceId', '');
			set(this.model.sam, 'workspaceId', res.application.workspace_id);
			set(this.model.sam, 'workspace', this.store.peekRecord('workspace', res.application.workspace_id));
			this.flashMessages.success(this.intl.t('fs.applications.add.messages.success', { 'name': res.application.name, 'isEdit': 'yes' }));
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).drop() moveWorkspace;

	@action
	viewMoreDescription(){
		this.descriptionLimit = this.descriptionLimit == 100 ? 2500 : 100;
		this.descriptionElipsis = this.descriptionElipsis ? false : true;
	}

	@action
	goToInstallationPage(){
		openUrl('admin/saas_management', null, true, this.integrationName );
	}

	@action
	toggleEnableInsight(){
		this.sam.save({adapterOptions: {
			inlineEdit: true
		}}).catch(() => {
			this.sam.rollbackAttributes();
		});
	}

	@action
	updateUsersView(params) {
		this.args.routeToUserWithParams(params)
		this.showLicenseMetricFullView = false;
	}

	@action
	singleDeleteSubmit() {
		let errorMsg = 'fs.errors.something_went_wrong';
		// delete call for sam
		this.model.sam.destroyRecord().then(() => {

			this.flashMessages.success(this.intl.t('fs.applications.detail.delete_success'));
			this.router.transitionTo('sam.index');

		}).catch((error) => {

			if (error.errors && error.errors[0].detail && error.errors[0].detail.code === 'invalid_value') {
				errorMsg = 'fs.applications.detail.delete_error';
			}

			this.flashMessages.danger(this.intl.t(errorMsg));
			this.singleDeleteToggle = false;

			// changing from uncommitted state to initial state to allow further operations on the model
			this.model.sam.transitionTo('loaded.saved');
		});
	}
	@action
	refreshSummaryAction(){
		this.getsSummaryDetails();
	}

	@action
	updateModal(val) {
		this.toggleModal = val;
	}
}

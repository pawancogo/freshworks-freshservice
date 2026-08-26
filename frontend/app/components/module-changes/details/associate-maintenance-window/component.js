/**
 * This component is used to list the maintenance windows  and allows the user
 * to associate the maintenance window to the change
 */
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { later, debounce } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import {
	filterServicesComponent,
	hasAnyServiceInComponents,
} from 'freshservice/utils/modules/status-page/service-group';
import { prepareErrorHandlingForFetch } from 'freshservice/utils/common';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';
import { handleTicketFormSubmitFailure } from 'freshservice/utils/ticket-details-util';
import { getChangeMatchingWindows } from 'freshservice/utils/modules/change/common';

export default class AssociateMaintenanceWindow extends Component {
	newLink = '/itil/maintenance_windows';

	@service currentAccount;
	@service currentUser;
	@service fetch;
	@service flashMessages;
	@service intl;
	@service store;
	@service('module-fields') moduleFieldsService;

	@tracked filteredChangeWindows = [];
	@tracked changeWindows = [];
	@tracked selectedMaintenanceWindow = null;
	@tracked initialSelectedMaintenanceWindow = null;
	@tracked isAddServicesModalOpen = false;
	@tracked statusMaintenance;

	@reads('args.model') change;
	@reads('args.savedModel') savedChange;
	@reads('args.statusPage') statusPage;

	constructor() {
		super(...arguments);
		this.loadMaintenanceWindows.perform();
	}

	get isSubmitButtonDisabled() {
		return (
			this.selectedMaintenanceWindow == this.initialSelectedMaintenanceWindow
		);
	}

	get isItamEnabled() {
		return this.currentAccount.hasTempFeature('itam_powered_from_device42');
	}

	get canShowEmptyState() {
		return !this.changeWindows?.length;
	}

	get canUpsertStatusPageMaintenance() {
		if (this.currentAccount.hasFeature('status_page')) {
			return this.currentUser.hasAbility(
				"upsert_status_page_maintenances",
				this.change.workspaceId
			);
		}
		return false;
	}

	/**
	 * This task is used to fetch list of maintenance windows that can be mapped to change
	 */
	@(task(function* () {
		const modelToRead = this.savedChange || this.change;
		try {
			const { maintenanceWindows, hasMatchingWindow, matchingWindows } = yield getChangeMatchingWindows({
				model: modelToRead,
				currentAccount: this.currentAccount,
				fetchService: this.fetch,
				handleFormSubmitFailure: this.onGetMatchingWindowsFailure,
				isDetailsPage: true
			});
			if (maintenanceWindows?.length) {
				this.store.pushPayload({ maintenance_windows: maintenanceWindows });
				this.changeWindows = matchingWindows?.map(({ id }) => this.store.peekRecord('maintenance-window', id));
				set(this, 'filteredChangeWindows', this.changeWindows);
				// when maintenance window is already associated with the change
				if (hasMatchingWindow) {
					this.initialSelectedMaintenanceWindow =
						this.filteredChangeWindows.find(
							({ id }) => +id === +this.change?.changeWindowId
						);
					set(
						this,
						'selectedMaintenanceWindow',
						this.initialSelectedMaintenanceWindow
					);
				}
				this.args.afterMatchingWindowsLoaded?.(this.changeWindows);
			}
		} catch(errorResponse) {
			return handleTicketFormSubmitFailure({
				flashMessages: this.flashMessages,
				intl: this.intl, errorResponse,
				moduleName: MODULE_CONFIG.module
			});
		}
	}).drop())
	loadMaintenanceWindows;

	/**
	 * This task will open `add services to status page` modal
	 * if any impacted services associated to this change are yet to be published to status page
	 * 
	 * ITAM Mode: Skips the legacy assets API call since backend blocks it with 404
	 * Legacy Mode: Uses the old flow with fetchAssociatedImpactedServices()
	 */
	@(task(function* () {
		try {
			yield this.statusPage.components;
			this.statusMaintenance = yield this.store.findRecord(
				'status-maintenance',
				this.selectedMaintenanceWindow.statusPageRefId,
				{
					adapterOptions: {
						page_id: this.statusPage.id,
						channel_id: this.change.id,
						channel_name: 'changes'
					},
				}
			);
			yield this.statusMaintenance.impactedServices;
			
			// In ITAM mode, skip the legacy impacted services check
			// The publishable-services API already handles the intersection of Change + Status Page services
			if (this.isItamEnabled) {
				// ITAM Mode: Just show success and close
				// The impacted services are managed through Device42/ITAM APIs
				// and the publishable-services endpoint handles filtering
				this.flashMessages.success(
					this.intl.t('fs.changes.maintenance_window.associated_successfully', { maintenanceWindowLabel: this.args.defaultFieldsWithCustomLabel.change_window })
				);
				later(() => {
					this.closeModal();
				}, 1000);
				return;
			}
			
			// Legacy Mode: Check if Change has impacted services not in Status Page Maintenance
			let filteredImpactedServiceIds = [];
			const impactedServicesResponse = yield this.change.fetchAssociatedImpactedServices();
			const associatedImpactedservices = impactedServicesResponse?.associated_impacted_services || [];
			
			if (associatedImpactedservices?.length) {
				const statusMaintenanceImpactedServiceIds =
					this.statusMaintenance.impactedServices?.map(
						(service) => service.settings.external_display_id
					) || [];
				const associatedImpactedserviceIds = associatedImpactedservices.map(
					(serviceObj) => serviceObj.service?.display_id
				);
				filteredImpactedServiceIds = associatedImpactedserviceIds.filter(
					(id) => !statusMaintenanceImpactedServiceIds?.includes(id)
				);
			}
			
			if (
				hasAnyServiceInComponents(
					this.statusPage.components.toArray(),
					filteredImpactedServiceIds
				)
			) {
				this.serviceComponents = filterServicesComponent(
					this.statusPage.components,
					(service) => {
						return filteredImpactedServiceIds?.includes(
							service.settings?.external_display_id
						);
					}
				);
				this.isAddServicesModalOpen = true;
			} else {
				this.flashMessages.success(
					this.intl.t('fs.changes.maintenance_window.associated_successfully', { maintenanceWindowLabel: this.args.defaultFieldsWithCustomLabel.change_window })
				);
				// using later to show the flashMessage alert before closing the form
				later(() => {
					this.closeModal();
				}, 1000);
			}
		} catch {
			this.flashMessages.danger(
				this.intl.t('fs.errors.something_went_wrong')
			);
		}
	}).drop())
	openAddServicesModal;

	/**
	 * This action is used to associate the selected maintenance window to the change
	 */
	@action
	async associateWindow() {
		if (this.selectedMaintenanceWindow?.id) {
			this.change.set('changeWindowId', this.selectedMaintenanceWindow.id);
			try {
				const resp = await this.change.updateChangeWindow();
				this.store.pushPayload(resp);
				if (this.selectedMaintenanceWindow.statusPageRefId && this.canUpsertStatusPageMaintenance) {
					await this.openAddServicesModal.perform();
				} else {
					this.flashMessages.success(
						this.intl.t(
							'fs.changes.maintenance_window.associated_successfully',
							{ maintenanceWindowLabel: this.args.defaultFieldsWithCustomLabel.change_window }
						)
					);
					// using later to show the flashMessage alert before closing the form
					later(() => {
						this.closeModal();
					}, 2000);
				}
			} catch(errorResponse) {
				return handleTicketFormSubmitFailure({
					flashMessages: this.flashMessages,
					intl: this.intl,
					errorResponse,
					moduleName: MODULE_CONFIG.module,
					changeLifecycleNavigation: this.args.changeLifecycleNavigation
				});
			}
		}
	}

	@action
	closeModal() {
		this.args.onAssociateMaintenanceWindow(this.selectedMaintenanceWindow);
	}

	@action
	onGetMatchingWindowsFailure(errorResponse) {
		const errorResponseForFetch = prepareErrorHandlingForFetch(errorResponse);
		handleTicketFormSubmitFailure({
			flashMessages: this.flashMessages,
			intl: this.intl, errorResponse: errorResponseForFetch,
			statusName: this.change['selectedStatusName']?.toLowerCase(),
			formFieldsHash: this.moduleFieldsService?.changeFormFieldHash,
			moduleName: MODULE_CONFIG.module
		});
	}

	/**
	 *
	 * @param {Object} model
	 * @param {string} fieldName
	 * @param {Object} value
	 * @description This action is triggered when user inputs in the search field
	 */
	@action
	onSearchMaintenanceWindows(value) {
		if (!value) {
			set(this, 'filteredChangeWindows', this.changeWindows);
		} else {
			const filteredList =
				this.changeWindows?.filter((window) =>
					window.name.includes(value)
				) || [];
			set(this, 'filteredChangeWindows', filteredList);
		}
	}

	/**
	 *
	 * @param {Object} value
	 * @description This will return the debounced `onSearchMaintenanceWindows` action
	 */
	@action
	debouncedOnSearchMaintenanceWindows(value) {
		debounce(this, this.onSearchMaintenanceWindows, value, 150);
	}
}

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { task } from 'ember-concurrency';
import { set, action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import moment from 'moment';
import { A } from '@ember/array';
import { URLS } from 'freshservice/constants/app-constants';

import translatePaths from 'freshservice/utils/translate-path-value';
import {
	STATUS_UPDATE_FORM_FIELDS,
	STATUS_UPDATE_VISIBILITY,
} from 'freshservice/constants/common/status-update/update';
import {
	helpdeskDateFormats,
	helpdeskTimeFormats,
} from 'freshservice/constants/date-time';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import {
	getServices,
	filterServicesComponent,
	cleanUpImpactedComponent,
} from 'freshservice/utils/modules/status-page/service-group';
import { getImpactedServiceState } from 'freshservice/utils/modules/status-page/impacted-services';
import {
	SERVICE_STATUS_NAMES,
	COMPONENT_TYPES,
	INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP,
} from 'freshservice/constants/admin/status-page/common';
import { STATUS_PAGES_URLS } from 'freshservice/constants/app-components/status-page';
import {
	createSelectAllRecord,
	clearSelectAllRecord,
} from 'freshservice/utils/modules/status-page/common';
import { SCHEDULE_MAINTENANCE_FORM_REMINDERS_MAP } from 'freshservice/constants/admin/status-page/maintenance';
import { getAllAssociatedImpactedServices, setNotificationOptions } from 'freshservice/utils/modules/status-page/maintenance';
export default class UpdateForm extends Component {
	@reads('args.statusUpdateModel') statusUpdateModel;
	@reads('args.updateSource') updateSource;
	//isMaintenanceUpdate is used to differentiate status-incident and status-maintenance, will be used to perform status-maintenance related changes.
	@reads('args.isMaintenanceUpdate') isMaintenanceUpdate;

	@service intl;
	@service store;
	@service dateTimeFormats;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;
	@service fetch;

	formSchema = null;
	disruptionAdapterOptions = null;
	statusUpdateFormFields = JSON.parse(JSON.stringify(STATUS_UPDATE_FORM_FIELDS));
	@tracked serviceComponents = A([]);
	@tracked impactedServices = A([]);
	@tracked associatedImpactedServices = A([]);
	@tracked areServicesUpdated = false;
	@tracked impactedServiceIds;
	@tracked isPrivateUpdate = false;

	constructor() {
		super(...arguments);
		this.setFormSchema();
		this.loadImpactedServicesFieldData.perform();
		this.disruptionAdapterOptions = {
			page_id: this.args.statusPage.id,
			channel_id: this.args.channelId,
			channel_name: this.args.channelName,
		};
		this.setUpdateFieldConfig.perform();
		this.initialStatusId = this.statusUpdateModel.status?.get('id');
		this.isPrivateUpdate =
			this.statusUpdateModel.visibility === STATUS_UPDATE_VISIBILITY.PRIVATE;
	}

	get profileLink() {
		return this.intl.formatMessage(URLS.USER_PROFILE_URL, {
			user: this.statusUpdateModel.user.get('id'),
		});
	}

	get updatedByMsg() {
		return this.intl.t(
			'fs.status_page.tickets.widget.update.incident_updated_by',
			{
				user: this.statusUpdateModel.user.get('displayName'),
				date: moment(this.statusUpdateModel.postedOn).format('MMM DD hh:mm A'),
				attr: `href="${this.profileLink}" target="_blank" rel="noopener noreferrer"`,
			}
		);
	}

	get selectAllModel() {
		return this.store.peekRecord('status-service', '-1');
	}

	get modalTitle() {
		return this.args.isNew
			? this.intl.t('fs.status_page.tickets.widget.add_update')
			: this.intl.t('fs.status_page.tickets.widget.update.form.edit_update');
	}

	get showImpactedServices() {
		return this.args.showImpactedServices || this.statusUpdateModel.isNew;
	}

	get isItamEnabled() {
		return this.currentAccount.hasTempFeature('itam_powered_from_device42');
	}

	get showModalHeaderBackBtnLink() {
		return (
			!this.statusUpdateModel.isNew || this.args.showModalHeaderBackBtnLink
		);
	}

	/**
	 * Has impacted services message
	 */
	get impactedServicesConfigurationState() {
		return getImpactedServiceState(
			this.associatedImpactedServices,
			this.serviceComponents,
			this.currentUser.hasAbility('manage_status_page_configs'),
			INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP
		);
	}

	/**
	 * Has Status Services customisation Link Attributes
	 */
	get configureStatusServicesLinkAttributes() {
		const route = STATUS_PAGES_URLS.SERVICE_SETTINGS
			.replace(':workspaceId', this.args.source.workspaceId)
			.replace(':statusPageId', this.args.statusPage.id);
		return `target="_blank" rel="noopener noreferrer" href=${route}`;
	}

	get statusUpdateHasDirtyAttributes() {
		// Direct attributes only (excluding relationships/associations)
		return this.statusUpdateModel.get('hasDirtyAttributes');
	}

	get isNew() {
		return this.statusUpdateModel.get('isNew');
	}
	
	get isStatusChanged() {
		return this.statusUpdateModel.status.get('id') !== this.initialStatusId;
	}

	get canSubmitForm() {
		if (this.isNew) {
			return Boolean(this.statusUpdateModel.changedAttributes()?.message);
		}
		return this.statusUpdateHasDirtyAttributes || this.isStatusChanged || this.areServicesUpdated;
	}

	get isASMEnabled() {
		return this.currentAccount.hasTempFeature('itom_sp_asm');
	}

	get isSilentUpdate() {
		return this.statusUpdateModel?.notify_channels?.length === 0;
	}

	@(task(function* () {
		let statusList = this.isMaintenanceUpdate
			? yield this.args.statusPage.maintenancesUpdateStatuses
			: yield this.args.statusPage.incidentsUpdateStatuses;
		const updateStatusSelectFieldConfig = this.formSchema.fields.find((field) => field.name === 'statusId')
		set(updateStatusSelectFieldConfig, 'options', statusList);
		// Disable the select dropdown and update the placeholder if the status list is empty
		if (statusList.length === 0) {
			set(updateStatusSelectFieldConfig, 'placeholder', this.intl.t('fs.status_page.tickets.widget.update.form.no_status_available'));
			set(updateStatusSelectFieldConfig, 'disabled', true);
		}
	}).drop())
	setUpdateFieldConfig;

	@(task(function* () {
		yield this.statusUpdateModel
			.save({
				adapterOptions: {
					...this.disruptionAdapterOptions,
					incident_id: this.updateSource.id,
					isMaintenanceUpdate: this.isMaintenanceUpdate
				},
			})
			.then(() => {
				this.saveIncidentTask.perform();
			})
			.catch((error) => {
				let errorMessage = this.intl.t('fs.status_page.tickets.widget.update.status_failed');
				const validationError = error.errors?.[0]?.detail;
		    if (validationError) {
			    errorMessage = this.intl.t(`fs.status_page.errors.${validationError.field}.${validationError.code}`);
		    }
				let code = error.errors?.[0]?.code;
				if (!(code === HTTP_STATUS_CODES.NotFound)) {
          this.flashMessages.danger(errorMessage);
				}
			});
	}).drop())
	saveUpdateTask;

	/**
	 * Function call to set impacted services
	 * Saved status page incident
	 */
	@(task(function* () {
		this.setImpactedServicesForSource();
		if(this.isMaintenanceUpdate) {
			this.setStatusMaintenanceNotifications();
		}

		yield this.updateSource
			.save({
				adapterOptions: {
					...this.disruptionAdapterOptions
				},
			})
			.then(() => {
				this.args.setReloadData(true);
				this.flashMessages.success(
					this.intl.t('fs.status_page.tickets.widget.update.new_update_success')
				);
				if(this.isMaintenanceUpdate && this.args.isNew){
					this.args.onScheduleMaintenanceUpdateFormCreated();
				}
				else {
					this.args.closeModal();
				}
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.status_page.tickets.widget.update.status_failed')
				);
			});
	}).drop())
	saveIncidentTask;

	/**
	 * 1. Fetched status page components and associated impacted services
	 * 2. Filtered status page services that are part of associated impacted services
	 * 3. Have set filtered service components, checkbox select/unselect status
	 */
	@(task(function* () {
		if (this.isItamEnabled) {
			// NEW: Call publishable-services API directly
			// Determine base path based on source type (channelName)
			let basePath;
			let workspaceId;
			
			if (this.isMaintenanceUpdate) {
				// For maintenance updates, check if it's from Change or standalone MW
				if (this.args.channelName === 'changes') {
					basePath = `changes/${this.args.channelId}`;
					// When called from Change page, source is the maintenance window created from that change
					// The MW inherits the workspace ID from the change
					workspaceId = this.args.source?.workspaceId;
				} else {
					basePath = `maintenance-windows/${this.args.source.id}`;
					workspaceId = this.args.source?.workspaceId;
				}
			} else {
				// For incident updates, always use tickets endpoint
				basePath = `tickets/${this.args.source.id}`;
				workspaceId = this.args.source?.workspaceId;
			}

			// Construct full endpoint URL
			const endpointUrl = `${basePath}/status/pages/${this.args.statusPage.id}/publishable-services`;

			try {
				const publishableResponse = yield this.fetch.request(endpointUrl, {
					method: 'GET',
					data: { workspace_id: workspaceId }
				});

				// Create proper Ember Data records
				this.serviceComponents = this.buildComponentsFromPublishable(
					publishableResponse.service_components || []
				);

				// Extract services once and reuse for both assignments
				const extractedServices = this.extractServicesFromComponents(this.serviceComponents);

				// Extract service IDs for internal tracking (ITAM mode: only external_entity_id)
				this.impactedServiceIds = extractedServices.map(service => service.settings?.external_entity_id);

				// Set associatedImpactedServices for validation logic
				// In ITAM mode, publishable-services already returns the intersection,
				// so all returned services are "associated impacted services"
				this.associatedImpactedServices = extractedServices;
			} catch (error) {
				this.handlePublishableServicesError(error);
			}

			if (this.isMaintenanceUpdate) {
				this.updateSource.notifyOptionsList = setNotificationOptions(this.updateSource);
				set(this.statusUpdateModel, 'maintenance', this.updateSource);
			}
		} else {
			// EXISTING: Two-step flow - UNCHANGED
			const statusPageComponents = yield this.args.statusPage.components;
			if (this.isMaintenanceUpdate) {
				yield this.getMaintenanceImpactedServicesIDs();
				this.updateSource.notifyOptionsList = setNotificationOptions(this.updateSource);
				//Setting this to apply validation on date
				set(this.statusUpdateModel, 'maintenance', this.updateSource);
			} else {
				yield this.getIncidentImpactedServicesIDs();
			}

			this.serviceComponents = filterServicesComponent(
				statusPageComponents,
				(service) => {
					return this.impactedServiceIds?.includes(
						service.settings?.external_display_id
					);
				}
			);
		}

		this.setInitialImpactedServices();
		
		// Set default status based on update type
		// This will be replaced when SHM supports multiple service statuses
		// For now, only change services that are in "operational" status
		// Keep existing statuses (partial_outage, major_outage) from SHM as-is
		const defaultStatus = this.isMaintenanceUpdate 
			? SERVICE_STATUS_NAMES.UNDER_MAINTENANCE 
			: SERVICE_STATUS_NAMES.PARTIAL_OUTAGE;
		
		// Only update services that are currently "operational" to the default status
		// This preserves existing non-operational statuses from SHM
		this.setServiceStatus(this.serviceComponents, SERVICE_STATUS_NAMES.OPERATIONAL, defaultStatus);
	}).drop())
	loadImpactedServicesFieldData

	/**
	 * Handle publishable-services API errors with appropriate error messages
	 * @param {Object} error - The error object from the API call
	 */
	handlePublishableServicesError(error) {
		const errorStatus = error?.status;
		let errorMessage = this.intl.t('fs.status_page.errors.publishable_services_fetch_failed');
		
		if (errorStatus === 403 || errorStatus === 401) {
			errorMessage = this.intl.t('fs.status_page.errors.publishable_services_permission_denied');
		} else if (errorStatus === 404) {
			errorMessage = this.intl.t('fs.status_page.errors.publishable_services_not_found');
		} else if (errorStatus >= 500) {
			errorMessage = this.intl.t('fs.status_page.errors.publishable_services_unavailable');
		}
		
		this.flashMessages.danger(errorMessage);
		this.serviceComponents = A([]);
		this.impactedServiceIds = A([]);
		this.associatedImpactedServices = A([]);
	}

	/**
	 * Build service components from publishable-services response
	 * NOTE: Using pushPayload would be ideal, but Ember Data fragments (settings)
	 * require manual creation since pushPayload doesn't handle fragments properly.
	 * This approach ensures proper reactivity and fragment initialization.
	 */
	buildComponentsFromPublishable(components, parentGroup = null) {
		if (!Array.isArray(components)) return A([]);
		
		return A(components
			.filter(comp => comp != null)
			.map(comp => {
				const isService = comp.type === 'Service';
				const modelName = isService ? 'status-service' : 'status-group';
				
				// Create proper Ember Data record for reactivity
				const record = this.store.createRecord(modelName, {
					name: comp.name,
					typeId: isService ? COMPONENT_TYPES.SERVICE : COMPONENT_TYPES.GROUP,
					status: comp.status || SERVICE_STATUS_NAMES.OPERATIONAL,
					groupId: comp.group_id || 0,
					workspaceId: comp.workspace_id,
					active: comp.active !== false,
					isExpanded: false,
					statusPage: this.args.statusPage,
					statusGroup: parentGroup
				});
				
				// Create settings fragment for services
				if (isService) {
					const settingsData = {};
					
					// ITAM mode: Only set D42 fields (external_entity_id, external_entity_type)
					// Backend's publishable-services returns 'id' which is the D42 service ID
					if (comp.id) {
						settingsData.external_entity_id = comp.id;
						settingsData.external_entity_type = 'device42_service';
					}
					
					// Always create settings fragment (even if empty) to prevent serialization errors
					record.settings = this.store.createFragment(
						'fragments/status-page/status-service-settings',
						settingsData
					);
				} else {
					// Groups also need settings fragment
					record.settings = this.store.createFragment(
						'fragments/status-page/status-group-settings',
						{
							expand_on_load: false
						}
					);
					
					// Recursively handle nested components for groups
					if (Array.isArray(comp.components) && comp.components.length > 0) {
						const nestedComponents = this.buildComponentsFromPublishable(comp.components, record);
						// Use 'components' for the actual Ember Data relationship
						record.set('components', nestedComponents);
						// Also set 'impactedComponents' for consistency with filtering pattern
						record.set('impactedComponents', nestedComponents);
					}
				}
				
				return record;
			})
		);
	}

	/**
	 * Extract all services from nested component hierarchy
	 */
	extractServicesFromComponents(components) {
		return getServices(components, 'impactedComponents');
	}

	/**
	 * Setting notifications from status maintenance to model
	 */

	setStatusMaintenanceNotifications() {
		const selectedOptions = this.updateSource.notifyOptionsList;
		const newNotifications = selectedOptions
			.filter(option => !this.updateSource.notifications.includes(option))
			.map(option => {
				const storeRecord = SCHEDULE_MAINTENANCE_FORM_REMINDERS_MAP[option];
				return this.store.createRecord('status-maintenance-notification', storeRecord);
			});
		this.updateSource.notifications = newNotifications;
	}

	/**
	 * getIncidentImpactedServicesIDs will fetch all associated impacted service to the incident
	 * and store their IDs
	 */
	async getIncidentImpactedServicesIDs() {
		this.associatedImpactedServices = await this.store.query(
			'associated-impacted-service',
			{ modulePlural: 'tickets', entityId: this.args.source.id }
		);
		this.impactedServiceIds = this.associatedImpactedServices?.map(
			(association) => +association.service.get('id')
		);
	}

	/**
	 * getMaintenanceImpactedServicesIDs store IDs of all associated impacted service to the maintenance
	 * Getting all the impacted services from all the pages,
	 * The getAllAssociatedImpactedServices function will return all the associated impacted services
	*/
	async getMaintenanceImpactedServicesIDs() {
		this.associatedImpactedServices = await getAllAssociatedImpactedServices(this.args.source)
		this.impactedServiceIds =
		this.associatedImpactedServices.map(
			(association) => +association.display_id
		);
	}

	/**
	 * Set status of impacted services as per the input
	 * @param { Array } impactedServiceComponent
	 * @param { String } existStatus
	 * @param { String } newStatus
	 */
	setServiceStatus(impactedServiceComponent, existStatus, newStatus) {
		impactedServiceComponent.forEach((comp) => {
			if (comp.typeId === COMPONENT_TYPES.SERVICE) {
				comp.status === existStatus && (comp.status = newStatus);
			} else {
				this.setServiceStatus(comp.impactedComponents, existStatus, newStatus);
			}
		});
	}

	/**
	 * Set initial value of this.impactedServices
	 */
	setInitialImpactedServices() {
		createSelectAllRecord(this.store, {
			status: this.isMaintenanceUpdate ? SERVICE_STATUS_NAMES.UNDER_MAINTENANCE : SERVICE_STATUS_NAMES.PARTIAL_OUTAGE,  // Placeholder for "Select All" option
		});
		const servicesArray = getServices(
			this.serviceComponents,
			'impactedComponents'
		);

		//If all services are selected, this.selectAllModel will have id -1
		if (servicesArray.length === this.updateSource.impactedServices.length) {
			set(this, 'impactedServices', A([this.selectAllModel]));
		} else {
			set(this, 'impactedServices', this.updateSource.impactedServices);
		}
	}

	/**
	 * Set selected impacted services of the form to the incident model
	 */
	setImpactedServicesForSource() {
		if (this.impactedServices.firstObject?.id === this.selectAllModel?.id) {
			const servicesArray = getServices(
				this.serviceComponents,
				'impactedComponents'
			);
			set(this.updateSource, 'impactedServices', servicesArray);
		} else {
			set(this.updateSource, 'impactedServices', this.impactedServices);
		}
	}

	/**
	 * Translated all form schema fields
	 * Initially set current account dateformat and current user timeformat in formschema
	 */

	setFormSchema() {
		const formSchema = translatePaths(this.statusUpdateFormFields, this.intl);
		const fieldsToFind = ['postedOn', 'message'];
		const foundFields = fieldsToFind.reduce((acc, fieldName) => {
			if (!acc[fieldName]) {
				acc[fieldName] = formSchema.fields.find(field => field.name === fieldName);
			}
			return acc;
		}, {});
		const { postedOn: startedOnField, message: messageField } = foundFields;
		const dateFormat =
			helpdeskDateFormats[this.dateTimeFormats.currentAccount.dateFormat];
		const timeFormat =
			helpdeskTimeFormats[this.dateTimeFormats.currentUser.timeFormat];
		set(startedOnField, 'fieldOptions', {
			...startedOnField.fieldOptions,
			dateFormat,
			twentyFourHrFormat: timeFormat,
			minDate: moment(this.updateSource.startedAt).add(-1, 'days'),
			maxDate: moment(),
			allowClear: false,
		});

		set(messageField, 'fieldOptions', {
			...messageField.fieldOptions,
			model: this.args.source,
			cannedResponseBackBtnText: this.modalTitle,
			insertCannedResponse: true,
			canShowCannedResponseBackBtn: true,
			parseCannedResponsePlaceholders: this.isMaintenanceUpdate ? false : true,
			workspaceId: this.args.source?.workspaceId
		});

		this.formSchema = formSchema;
	}

	setRollbackAttributes() {
		this.statusUpdateModel.rollbackAttributes();
		const services = this.store.peekAll('status-service');
		services.forEach((service) => {
			service.rollbackAttributes();
		});
	}

	/**
	 * Saves an incident status update, validating required fields first.
	 *
	 * For new updates, the update is always saved. For existing updates, the save
	 * operation depends on the changes: status, message, or postedOn changes trigger
	 * a status update save; otherwise, only impacted services are saved.
	 */
	@action
	async saveUpdate() {
		let { validations } = await this.statusUpdateModel.validate();
		if (validations.isValid) {
			// Validation check is always done
			if (this.isNew) {
				this.saveUpdateTask.perform();
			} else {
				// If update only on custom status or message or postedOn
				if (this.statusUpdateHasDirtyAttributes || this.isStatusChanged) {
					this.saveUpdateTask.perform();
				} else {
					// If update only on impacted services
					this.saveIncidentTask.perform();
				}
			}
		}
	}

	@action
	onPrivateUpdateToggle(value) {
		this.isPrivateUpdate = value;
		this.statusUpdateModel.set(
			'visibility',
			value ? STATUS_UPDATE_VISIBILITY.PRIVATE : STATUS_UPDATE_VISIBILITY.PUBLIC
		);
		// If the update is new, set the notify_channels to an empty array if the private update is enabled
		if (this.statusUpdateModel.isNew) {
			this.statusUpdateModel.set('notify_channels', value ? [] : [1]);
		}
		
	}

	/**
	 * on click of cancel button of modal, roll back attributes and close modal by callback function
	 */
	@action
	cancelModal(shouldCloseIncidentDetails) {
		this.setRollbackAttributes();
		this.args.closeModal(shouldCloseIncidentDetails);
	}

	/**
	 * on select/unselect of checkbox in impacted services, setting the service status
	 * Cases: 1. On select of checkbox: status -> Partial outage  2. On unselect of checkbox: status -> Default status
	 * @param { Object } model
	 * @param { Boolean } isSelected
	 * @param { Array } selectedServices -> statusServices of the impacted services
	 */
	@action
	onSelect(model, isSelected, selectedServices) {
		if (!isSelected) {
			model.id === '-1' ? (model.status = '') : set(model, 'status', null);
			selectedServices = selectedServices.filter(
				(service) => service.id !== model.id
			);
		}
		set(this, 'impactedServices', A([...selectedServices]));
		this.areServicesUpdated = true;
	}

	@action
	onServiceUpdateStatus() {
		this.areServicesUpdated = true;
	}

	/**
	 * Recursively unload Ember Data records to prevent memory leaks
	 * Called when modal is closed to clean up ITAM-created records
	 */
	unloadComponentsRecursively(components) {
		components.forEach(comp => {
			// Recursively handle nested components first
			if (comp.impactedComponents && Array.isArray(comp.impactedComponents)) {
				this.unloadComponentsRecursively(comp.impactedComponents);
			}
			
			// Unload the record if it's new (not saved to backend)
			// This removes it from Ember Data store and frees memory
			if (comp.isNew && !comp.isDeleted) {
				try {
					comp.unloadRecord();
				} catch (e) {
					// Record might already be unloaded, ignore error
				}
			}
		});
	}

	willDestroy() {
		//TODO:ITOM:SM => Need to destroy update record if clicked on cancel or closed the modal
		super.willDestroy(...arguments);
		clearSelectAllRecord(this.store);
		
		// Clean up ITAM-created Ember Data records to prevent memory leaks
		if (this.isItamEnabled && this.serviceComponents) {
			this.unloadComponentsRecursively(this.serviceComponents);
		}
		
		// Legacy cleanup for non-ITAM mode
		cleanUpImpactedComponent(this.serviceComponents);
	}
}

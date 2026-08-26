/**
 * This component is used to publish the change in status page from schedule maintenance , using "UiComponents::UiModal" to get side model.
 * Using dynamic form to get the all fields.
 * Requires status-maintenance model, status-page model and maintenance window model
 * Component used for publishing maintenance.
 */
import Component from '@glimmer/component';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { later } from '@ember/runloop';
import { inject as service } from '@ember/service';
import translatePaths from 'freshservice/utils/translate-path-value';
import { SCHEDULE_MAINTENANCE_FORM_ERRORS,
	SCHEDULE_MAINTENANCE_FORM_REMINDERS_MAP,
	SCHEDULE_MAINTENANCE_FORM_SCHEMA,
	SCHEDULE_MAINTENANCE_IMPACTED_SERVICES_MESSAGES_MAP } from 'freshservice/constants/admin/status-page/maintenance';
import {
	filterServicesComponent, getServices,
} from 'freshservice/utils/modules/status-page/service-group';
import { task } from 'ember-concurrency';
import { A } from '@ember/array';
import moment from 'moment';
import { getImpactedServiceState } from 'freshservice/utils/modules/status-page/impacted-services';
import { getAllAssociatedImpactedServices, setNotificationOptions } from 'freshservice/utils/modules/status-page/maintenance';
import {
	SERVICE_STATUS_NAMES,
} from 'freshservice/constants/admin/status-page/common';
import { STATUS_PAGES_URLS } from 'freshservice/constants/app-components/status-page';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import {
	createSelectAllRecord
} from 'freshservice/utils/modules/status-page/common';
import {
	helpdeskDateFormats,
	helpdeskTimeFormats,
} from 'freshservice/constants/date-time';
export default class StatusPageMaintenanceForm extends Component {
	formSchema;

	@service store;
	@service dateTimeFormats;
	@service flashMessages;
	@service currentUser;
	@service intl;
	@service moment;
	@service currentAccount;
	@service fetch;

	@reads('args.closeScheduleMaintenanceForm') closeScheduleMaintenanceForm;
	@reads('args.statusMaintenance') statusMaintenance;
	@reads('args.maintenanceWindow') maintenanceWindow;
	@reads('args.maintenanceWindow.displayId') maintenanceWindowDisplayId;
	@reads('args.maintenanceWindow.detailsPageUrl') maintenanceWindowLink;
	@reads('args.statusPage') statusPage;
	@reads('args.changeModel') change;
	@reads('args.fromChangePage') fromChangePage;

	@tracked selectAllModel = this.store.peekRecord('status-service', '-1');
	@tracked impactedServices = A([this.selectAllModel]);
	@tracked serviceComponents = A([]);
	@tracked associatedImpactedServices = A([]);
	@tracked configureStatusServicesLinkAttributes;
	@tracked scheduleMaintenanceDate;
	@tracked isEditMaintenance = false;
	@tracked disableSubmitBtn = true;

	/**
	 * Has impacted services message
	 */

	get impactedServicesConfigurationState() {
		let associatedServices = this.associatedImpactedServices || A([]);
		return getImpactedServiceState(
			associatedServices,
			this.serviceComponents,
			this.currentUser.hasAbility('manage_status_page_configs'),
			SCHEDULE_MAINTENANCE_IMPACTED_SERVICES_MESSAGES_MAP
		);
	}
	get maintenanceTitle() {
		return this.isEditMaintenance? "fs.status_page.schedule_maintenance.form.edit_title" : "fs.status_page.schedule_maintenance.form.title"
	}

	get isMaintenanceWindowExist() {
		return !!this.maintenanceWindow.id;
	}

	get canShowImpactedServicesAlertInChange() {
		return this.serviceComponents?.length;
	}

	get isItamEnabled() {
		return this.currentAccount.hasTempFeature('itam_powered_from_device42');
	}

	get isASMEnabled() {
		return this.currentAccount.hasTempFeature('itom_sp_asm');
	}
	
	constructor() {
		super(...arguments);
		createSelectAllRecord(this.store, {
			status: SERVICE_STATUS_NAMES.UNDER_MAINTENANCE,
		});
		this.loadImpactedServices.perform();
		this.isEditMaintenance = !this.statusMaintenance.isNew;
		const workspaceId = this.fromChangePage ? this.change?.workspaceId : this.maintenanceWindow?.workspaceId;
		this.configureStatusServicesLinkAttributes = `target="_blank" rel="noopener noreferrer" href=${STATUS_PAGES_URLS.SERVICE_SETTINGS
			.replace(':workspaceId', workspaceId)
			.replace(':statusPageId', this.statusPage?.id)}`;
		this.setFormSchema();
	}

	/**
	 * Function on saving the status-maintenance form fields, on successful close the model else throw the error.
	 */

	@(task(function* () {
		this.setImpactedServices();
		const notifications = this.statusMaintenance.notifyOptionsList
		.map(option => {
			if(!this.statusMaintenance.notifications.includes(option)) {
				const storeRecord = SCHEDULE_MAINTENANCE_FORM_REMINDERS_MAP[option];
				return this.store.createRecord('status-maintenance-notification', storeRecord);
			}
		});

		this.statusMaintenance.notifications = notifications;

		yield this.statusMaintenance
			.save({
				adapterOptions: {
					page_id: this.statusPage.id,
					channel_name: this.fromChangePage ? 'changes' : 'maintenance-windows',
					channel_id: this.fromChangePage ? this.change.id : this.maintenanceWindow.id
				},
			})
			.then(() => {
				const successMessage = this.isEditMaintenance ? 'fs.status_page.schedule_maintenance.form.maintenance_updated_successfully' : 'fs.status_page.schedule_maintenance.form.maintenance_published_successfully'
				this.flashMessages.success(this.intl.t(successMessage, {maintenanceWindowLabel: this.args.defaultFieldsWithCustomLabel.change_window}));
				later(() => {
					this.args.onScheduleMaintenanceSaved(true);
				}, 2000);

				/**
				 * Roll back status services to reset to default status after saving the form
				 * To avoid conflicts while display the services in SM details page
				 */
				const services = this.store.peekAll('status-service');
				services.forEach((service) => {
					service.rollbackAttributes();
				});
			})
			.catch((error) => {
				const codeErrorMessageKeyMap = {
					[SCHEDULE_MAINTENANCE_FORM_ERRORS.MAINTENANCE_ALREADY_PUBLISHED]: 'fs.status_page.schedule_maintenance.form.maintenance_already_published',
					[SCHEDULE_MAINTENANCE_FORM_ERRORS.CAN_NOT_BE_EARLIER_THAN_START]: 'fs.status_page.schedule_maintenance.form.end_cannot_earlier_than_start',
					[SCHEDULE_MAINTENANCE_FORM_ERRORS.IS_NOT_VALID_ISO]: 'fs.status_page.schedule_maintenance.form.invalid_date',
					[SCHEDULE_MAINTENANCE_FORM_ERRORS.INVALID_START_DATE]: 'fs.status_page.schedule_maintenance.form.invalid_start_date',
					[SCHEDULE_MAINTENANCE_FORM_ERRORS.PAST_DATE_NOT_ALLOWED]: 'fs.status_page.schedule_maintenance.form.past_date_not_allowed'
				};

				let errorMessageKey = 'fs.errors.something_went_wrong';
				const errorCode = error?.errors?.[0]?.detail?.code;
				if (errorCode) {
					errorMessageKey = codeErrorMessageKeyMap[errorCode];
				}
				let code = error.errors?.[0]?.code;
				if (!(code === HTTP_STATUS_CODES.NotFound)) {
					this.flashMessages.danger(this.intl.t(errorMessageKey));
				}
			});
	}).restartable())
	saveStatusMaintenance;

	/**
	 * Create maintenance window using status maintenance data
	 */
	@(task(function* () {
		this.maintenanceWindow.setProperties({
			name: this.statusMaintenance.title,
			description: this.statusMaintenance.description,
			startTime: this.statusMaintenance.startedAt,
			endTime: this.statusMaintenance.endedAt,
			workspaceId: this.change.workspaceId,
			// Always enable alert suppression for the maintenance window.
			alertSuppression: true,
		});
		const changeWindow = yield this.maintenanceWindow.save({
			adapterOptions: {
				createMaintenanceWindow: true
			}
		});
		this.change.set('changeWindowId', parseInt(changeWindow.id));

		yield this.change
			.updateChangeWindow().then((resp) => {
				this.store.pushPayload(resp);
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});

		yield this.saveStatusMaintenance.perform();
	}).drop())
	saveMaintenanceWindow;

	/**
	 * Fetched status page components and associated impacted services
	 * Filtered configured status page services from associated impacted services
	 * Have set filtered service components, checkbox select/unselect status
	 * Getting all the impacted services from all the pages,
	 * The getAllAssociatedImpactedServices function will return all the associated impacted services
	 */

	@(task(function* () {
		if (this.isItamEnabled) {
			// NEW: Call publishable-services API directly
			// Simple logic: If Change exists, use Change endpoint. Otherwise fallback.
			
			if (this.change?.id) {
				// Use Change endpoint - covers ALL cases from Change page:
				// 1. Creating new MW from Change page
				// 2. Publishing SPM from Change page
				// 3. Any MW operations initiated from Change context
				try {
					const publishableResponse = yield this.fetch.request(
						`changes/${this.change.id}/status/pages/${this.statusPage.id}/publishable-services`,
						{ 
							method: 'GET',
							data: { workspace_id: this.change.workspaceId }
						}
					);
					
					// Create proper Ember Data records
					this.serviceComponents = this.buildComponentsFromPublishable(
						publishableResponse.service_components || []
					);
				} catch (error) {
					this.handlePublishableServicesError(error);
				}
			} else if (this.maintenanceWindow?.id && !this.maintenanceWindow.isNew) {
				// Use MW endpoint ONLY for standalone MW management (not from Change page)
				try {
					const publishableResponse = yield this.fetch.request(
						`maintenance-windows/${this.maintenanceWindow.id}/status/pages/${this.statusPage.id}/publishable-services`,
						{ 
							method: 'GET',
							data: { workspace_id: this.maintenanceWindow.workspaceId }
						}
					);
					
					// Create proper Ember Data records
					this.serviceComponents = this.buildComponentsFromPublishable(
						publishableResponse.service_components || []
					);
				} catch (error) {
					this.handlePublishableServicesError(error);
				}
			} else {
				// Fallback: Show all status page services
				this.serviceComponents = yield this.statusPage.components;
			}
			
		} else {
			// EXISTING: Two-step flow - UNCHANGED
			const shoulGetChangeImpactedServices = !this.maintenanceWindow.id;
			const model = shoulGetChangeImpactedServices ? this.change : this.maintenanceWindow;
			this.associatedImpactedServices = yield getAllAssociatedImpactedServices(model, shoulGetChangeImpactedServices);
			const statusPageComponents = yield this.statusPage.components;
			const impactedServiceIds =
				this.associatedImpactedServices?.map(
					(association) => +association.display_id
				);
			this.serviceComponents = filterServicesComponent(
				statusPageComponents,
				(service) => {
					return impactedServiceIds?.includes(
						service.settings?.external_display_id
					);
				}
			);
		}
	}).drop())
	loadImpactedServices;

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
				const COMPONENT_TYPES = { SERVICE: 1, GROUP: 2 };
				
				// Create proper Ember Data record for reactivity
				const record = this.store.createRecord(modelName, {
					name: comp.name,
					typeId: isService ? COMPONENT_TYPES.SERVICE : COMPONENT_TYPES.GROUP,
					status: comp.status || SERVICE_STATUS_NAMES.UNDER_MAINTENANCE,
					groupId: comp.group_id || 0,
					workspaceId: comp.workspace_id,
					active: comp.active !== false,
					isExpanded: false,
					statusPage: this.statusPage,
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
	 * Set selected impacted services of the form to the statusMaintenance model
	 */

	setImpactedServices() {
		if (this.impactedServices.firstObject?.id === this.selectAllModel.id) {
			const servicesArray = getServices(
				this.serviceComponents,
				'impactedComponents'
			);
			set(this.statusMaintenance, 'impactedServices', servicesArray);
		} else {
			set(this.statusMaintenance, 'impactedServices', this.impactedServices);
		}
	}

	/**
	 * Initializing formSchema
	 */

	setFormSchema() {
		const formSchema = translatePaths(
			SCHEDULE_MAINTENANCE_FORM_SCHEMA(this.moment),
			this.intl
		);

		/**
		 * Time rounded-off to nearest 30 minutes multiple.
		 */
		let currentTime = moment();
		let minutes = currentTime.minutes();
		let minutesToAdd = 30 - (minutes % 30);
		let roundedTime = currentTime
			.add(minutesToAdd, 'minutes')
			.startOf('minute');

		const maintenanceStartDateTime = moment(this.maintenanceWindow.startTime);
		const currentDateTime = moment(roundedTime.toDate());
		const scheduleMaintenanceDateTime = maintenanceStartDateTime < currentDateTime ? roundedTime.toDate() : this.maintenanceWindow.startTime
		const fieldsToFind = [
			'changePeriod',
			'description',
			'autoCloseOnEndDateSettings',
		];
		const foundFields = fieldsToFind.reduce((acc, fieldName) => {
			if (!acc[fieldName]) {
					acc[fieldName] = formSchema.fields.find(field => field.name === fieldName);
			}
			return acc;
		}, {});

		const {
			changePeriod: startedOnField,
			description: descriptionField,
			autoCloseOnEndDateSettings: autoCloseSettingsField,
		} = foundFields;
		set(descriptionField, 'fieldOptions', {
			...descriptionField.fieldOptions,
			workspaceId: this.fromChangePage ? this.change.workspaceId : this.maintenanceWindow.workspaceId,
			insertCannedResponse: true,
			parseCannedResponsePlaceholders: false,
			canShowCannedResponseBackBtn: true
		});
		// Locate the toggle field within the auto-close settings field group
		const autoCloseToggleField = autoCloseSettingsField?.fields?.find(
			(field) => field.name === 'auto_close_on_end_date_toggle'
		);

		// Attach custom handler to update the model when the toggle changes
		if (autoCloseToggleField) {
			set(autoCloseToggleField, 'fieldOptions', {
				...autoCloseToggleField.fieldOptions,
				onToggle: this.onUpdateModel
			});
		}

		if(this.isEditMaintenance) {
			this.statusMaintenance.notifyOptionsList = setNotificationOptions(this.statusMaintenance);
			this.impactedServices = this.statusMaintenance.impactedServices;
		}
		else {
			this.statusMaintenance.startedAt = moment(scheduleMaintenanceDateTime);
			startedOnField.fields[1].fieldOptions.minDate = moment(scheduleMaintenanceDateTime).add(-1, 'days');
		}
		startedOnField.fields[0].fieldOptions.minDate = moment(scheduleMaintenanceDateTime).add(-1, 'days');
		const dateFormat = helpdeskDateFormats[this.dateTimeFormats.currentAccount.dateFormat];
		const twentyFourHrFormat = helpdeskTimeFormats[this.dateTimeFormats.currentUser.timeFormat];
		for (const field of startedOnField.fields) {
			field.fieldOptions.dateFormat = dateFormat;
			field.fieldOptions.twentyFourHrFormat = twentyFourHrFormat;
		}
		this.formSchema = formSchema;
	}

	/**
	 * Action on cancel side model, rollback all the attributes and close side-model
	 */

	@action
	onCancel() {
		this.statusMaintenance.rollbackAttributes();
		if(this.isEditMaintenance) {
			this.closeScheduleMaintenanceForm(true);
			this.args.onScheduleMaintenanceSaved(false);
		}
		else {
			this.closeScheduleMaintenanceForm(false);
		}
	}

	@action
	onSelect(model, isSelected, selectedServices) {
		set(this, 'impactedServices', A([...selectedServices]));
		this.statusMaintenance.send('becomeDirty');
		this.disableSubmitBtn = false;
	}

	@action
	onUpdateModel(model, fieldName, value) {
		set(model, fieldName, value);
		this.disableSubmitBtn = false;
	}

	@action
	onFieldChange() {
		this.statusMaintenance.send('becomeDirty');
	}

	/**
	 * Action on saving the form, call saving function and then close the side-model
	 * Setting notification reminders before saving the form
	 */

	@action
	onSave() {
		let { validations, hasDirtyAttributes } = this.statusMaintenance;
		if (validations.isValid && hasDirtyAttributes) {
			this.publishMaintenanceWindow();
		}
	}

	/**
	 * This action is used to handle publishing maintenance with/without maintenance window
	 */
	@action
	publishMaintenanceWindow() {
		this.disableSubmitBtn = true;
		if(this.maintenanceWindow.id) {
			this.saveStatusMaintenance.perform();
		} else {
			this.saveMaintenanceWindow.perform();
		}
	}
	
	/**
	 * Handles template selection.
	 * Updates the status incident title and description, and enables the submit button.
	 * @param {Object} selectedTemplate - The selected template containing title and description.
	 */
	@action
	onTemplateSelect(selectedTemplate) {
		this.statusMaintenance.set('title', selectedTemplate.title);
		this.statusMaintenance.set('description', selectedTemplate.description);
		this.disableSubmitBtn = false;
	}

	/**
	 * Recursively unload Ember Data records to prevent memory leaks
	 * Called when modal is closed to clean up ITAM-created records
	 */
	unloadComponentsRecursively(components) {
		components.forEach(comp => {
			// Guard against null/undefined components
			if (!comp) return;
			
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
		super.willDestroy(...arguments);
		
		// Clean up ITAM-created Ember Data records to prevent memory leaks
		if (this.isItamEnabled && this.serviceComponents) {
			this.unloadComponentsRecursively(this.serviceComponents);
		}
	}
}

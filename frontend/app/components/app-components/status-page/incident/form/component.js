import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { task } from 'ember-concurrency';
import { set, setProperties, action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import moment from 'moment';
import { A } from '@ember/array';

import translatePaths from 'freshservice/utils/translate-path-value';
import { STATUS_PAGE_INCIDENT_FORM_FIELDS, RESOLVED_ON_VALIDATION_MESSAGE_KEYS } from 'freshservice/constants/common/status-page-incident/incident';
import {
	helpdeskDateFormats,
	helpdeskTimeFormats,
} from 'freshservice/constants/date-time';
import {
	getServices,
	filterServicesComponent,
	cleanUpImpactedComponent,
} from 'freshservice/utils/modules/status-page/service-group';
import {
	getImpactedServiceState,
	mapMajorIncidentTypeToSPServiceStatus,
} from 'freshservice/utils/modules/status-page/impacted-services';
import {
	SERVICE_STATUS_NAMES,
	COMPONENT_TYPES,
	INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP,
} from 'freshservice/constants/admin/status-page/common';
import { STATUS_PAGES_URLS } from 'freshservice/constants/app-components/status-page';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import {
	createSelectAllRecord,
	clearSelectAllRecord,
} from 'freshservice/utils/modules/status-page/common';
import { getStatusIncidentEndedAtValidations } from 'freshservice/utils/modules/status-page/validations';

export default class IncidentForm extends Component {
	@reads('args.statusIncident') statusIncident;

	@service intl;
	@service store;
	@service dateTimeFormats;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;
	@service fetch;

	formSchema = null;
	@tracked serviceComponents = A([]);
	@tracked impactedServices = A([]);
	@tracked isNewStatusIncident = false;
	@tracked associatedImpactedServices = A([]);
	@tracked disableSubmitBtn = true;
	@tracked hintConfig = {
		endedAt: 'ui-components/form-fields/form-hint'
	};

	constructor() {
		super(...arguments);
		this.setFormSchema();
		// add validations and hint component for endedAt field
		this.buildValidationsAndHintForEndedAt();
		this.loadServiceComponents.perform();
	}

	get selectAllModel() {
		return this.store.peekRecord('status-service', '-1');
	}

	get statusDisableTooltipMessage() {
		return this.intl.t(
			'fs.status_page.incident.form.impacted_services.disabled_tooltip'
		);
	}

	get modalSubmitButton() {
		return this.statusIncident.isNew
			? this.intl.t('fs.form.button.publish')
			: this.intl.t('fs.form.button.save');
	}

	get modalTitle() {
		return this.statusIncident.isNew
			? this.intl.t('fs.status_page.tickets.widget.publish_incident')
			: this.intl.t('fs.status_page.tickets.widget.incident.edit');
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

	get isItamEnabled() {
		return this.currentAccount.hasTempFeature('itam_powered_from_device42');
	}

	get isASMEnabled() {
		return this.currentAccount.hasTempFeature('itom_sp_asm');
	}
	/**
	 * Function call to set impacted services
	 * Saved status page incident
	 */
	@(task(function* () {
		this.setImpactedServices();
		this.isNewStatusIncident = this.statusIncident.isNew;
		yield this.statusIncident
			.save({
				adapterOptions: {
					page_id: this.args.statusPage.id,
					channel_id: this.args.source.id
				},
			})
			.then(() => {
				this.flashMessages.success(
					this.intl.t(
						'fs.status_page.incident.form.status_page_published_successfully'
					)
				);
				if (this.isNewStatusIncident) {
					this.args.onSave();
				}
				this.args.closeModal();
			})
			.catch((error) => {
				let errorMessage = this.intl.t('fs.errors.something_went_wrong');
				const validationError = error.errors?.[0]?.detail;
		    if (validationError) {
					const errorKey = `fs.status_page.errors.${validationError.field}.${validationError.code}`;
					if (this.intl.exists(errorKey)) {
						errorMessage = this.intl.t(errorKey);
					}
		    }
				let code = error.errors?.[0]?.code;
				if (!(code === HTTP_STATUS_CODES.NotFound)) {
          this.flashMessages.danger(errorMessage);
				}
			});
	}).restartable())
	saveIncidentTask;

	/**
	 * 1. Fetched status page components and associated impacted services
	 * 2. Filtered status page services that are part of associated impacted services
	 * 3. Have set filtered service components, checkbox select/unselect status
	 */
	@(task(function* () {
		if (this.isItamEnabled) {
			// NEW: Call publishable-services API directly
			try {
				const publishableResponse = yield this.fetch.request(
					`tickets/${this.args.source.id}/status/pages/${this.args.statusPage.id}/publishable-services`,
					{ 
						method: 'GET',
						data: { workspace_id: this.args.source.workspaceId }
					}
				);
				
				// Create proper Ember Data records
				this.serviceComponents = this.buildComponentsFromPublishable(
					publishableResponse.service_components || []
				);
				
				// Populate associatedImpactedServices for validation logic
				const servicesArray = getServices(this.serviceComponents, 'impactedComponents');
				this.associatedImpactedServices = A(servicesArray.map(service => ({
					service: service,
					display_id: service.settings?.external_display_id || service.id
				})));
				
			} catch (error) {
				this.handlePublishableServicesError(error);
			}
			
		} else {
			// EXISTING: Two-step flow - UNCHANGED
			const statusPageComponents = yield this.args.statusPage.components;
			this.associatedImpactedServices = yield this.store.query(
				'associated-impacted-service',
				{ modulePlural: 'tickets', entityId: this.args.source.id }
			);
			const impactedServiceIds = this.associatedImpactedServices?.map(
				(association) => +association.service.get('id')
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
		
		this.setInitialImpactedServices();
		
		// Set default status based on major incident type
		// This will be replaced when SHM supports multiple service statuses
		const defaultStatus = this.statusIncident.isNew 
			? mapMajorIncidentTypeToSPServiceStatus(this.args?.source?.savedCustomFields?.major_incident_type)
			: SERVICE_STATUS_NAMES.PARTIAL_OUTAGE;
		
		// Only update services that are currently "operational" to the default status
		// This preserves existing non-operational statuses from SHM
		this.setServiceStatus(this.serviceComponents, SERVICE_STATUS_NAMES.OPERATIONAL, defaultStatus);
	}).drop())
	loadServiceComponents;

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
	 * Adds validations for endedAt field if
	 * 1. the incident is resolved
	 */
	buildValidationsAndHintForEndedAt() {
		if (
			this.statusIncident.status === 2
		) {
			this.statusIncident.reopen(
				getStatusIncidentEndedAtValidations(RESOLVED_ON_VALIDATION_MESSAGE_KEYS.EDIT_FORM)
			);
			this.hintConfig = undefined;
		}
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
				// If the incident is new or the status of the service is the same as the existing status, set the status to the new status
				if (this.statusIncident.isNew || comp.status === existStatus) {
					set(comp, 'status', newStatus);
				}
			} else if (Array.isArray(comp.impactedComponents)) {
				this.setServiceStatus(comp.impactedComponents, existStatus, newStatus);
			}
		});
	}

	/**
	 * Set initial value of this.impactedServices
	 */
	setInitialImpactedServices() {
		/**
		 * To fetch the impacted services in the form, create or fetch the record with default id as -1
		 */
		createSelectAllRecord(this.store, {
			status: SERVICE_STATUS_NAMES.PARTIAL_OUTAGE,  // Placeholder for "Select All" option
		});
		const servicesArray = getServices(
			this.serviceComponents,
			'impactedComponents'
		);

		/**
		 * If all services are selected, this.selectAllModel will have id -1
		 */
		if (servicesArray.length === this.statusIncident.impactedServices.length || this.statusIncident.isNew) {
			set(this, 'impactedServices', A([this.selectAllModel]));
		} else {
			set(this, 'impactedServices', this.statusIncident.impactedServices);
		}
	}

	/**
	 * Set selected impacted services of the form to the incident model
	 */
	setImpactedServices() {
		if (this.impactedServices.firstObject?.id === this.selectAllModel.id) {
			const servicesArray = getServices(
				this.serviceComponents,
				'impactedComponents'
			);
			set(this.statusIncident, 'impactedServices', servicesArray);
		} else {
			set(this.statusIncident, 'impactedServices', this.impactedServices);
		}
	}

	/**
	 * @param {Object} field
	 * @param {string} dateFormat
	 * @param {string} timeFormat
	 * Set startedAt field options
	 */
	setStartedAtFieldOptions(field, dateFormat, timeFormat) {
		set(field, 'fieldOptions', {
			...field.fieldOptions,
			dateFormat,
			twentyFourHrFormat: timeFormat,
			minDate: moment().add(-90, 'days'),
			maxDate: moment()
		});
	}

	/**
	 * @param {Object} field
	 * @param {string} dateFormat
	 * @param {string} timeFormat
	 * Set endedAt field options
	 */
	setEndedAtFieldOptions(field, dateFormat, timeFormat) {
		if(this.statusIncident.status === 2) {
			// endedAt field is editable only for resolved incidents
			setProperties(field, {
				...field,
				editable: true,
				required: true,
				hint: undefined,
				fieldClasses: '',
				fieldOptions: {
					...field.fieldOptions,
					dateFormat,
					hintPosition: undefined,
					twentyFourHrFormat: timeFormat,
					maxDate: moment().endOf('day'),
					minDate: moment().add(-90, 'days')
				},
			});
		}
	}

	/**
	 * @param {Object} field
	 * Set description field options
	 */
	setDescriptionFieldOptions(field) {
		set(field, 'fieldOptions', {
			...field.fieldOptions,
			model: this.args.source,
			cannedResponseBackBtnText: this.modalTitle,
			workspaceId: this.args.source?.workspaceId
		});
	}

	/**
	 * Translated all form schema fields
	 * Initially set current account dateformat and current user timeformat in formschema
	 */
	setFormSchema() {
		const fields = STATUS_PAGE_INCIDENT_FORM_FIELDS.fields.reduce((acc, field) => {
			if (field.flag && !this.currentAccount.hasTempFeature(field.flag)) {
				return acc;
			}
			const { fieldOptions = {} } = field;
			acc.push({ ...field, fieldOptions: { ...fieldOptions } });
			return acc;
		}, []);
		let formSchema = { ...STATUS_PAGE_INCIDENT_FORM_FIELDS, fields };
		formSchema = translatePaths(formSchema,this.intl);

		const dateFormat =
			helpdeskDateFormats[this.dateTimeFormats.currentAccount.dateFormat];
		const timeFormat =
			helpdeskTimeFormats[this.dateTimeFormats.currentUser.timeFormat];

		// Set options for fields
		formSchema.fields.forEach((field) => {
			switch (field.name) {
				case 'startedAt':
					this.setStartedAtFieldOptions(field, dateFormat, timeFormat);
					break;
				case 'endedAt':
					this.setEndedAtFieldOptions(field, dateFormat, timeFormat);
					break;
				case 'description':
					this.setDescriptionFieldOptions(field);
					break;
			}
		});

		this.formSchema = formSchema;
	}
	
	// Rollback attributes for the incident and the services
	rollbackAttributes() {
		this.statusIncident.rollbackAttributes();
		const services = this.store.peekAll('status-service');
		services.forEach((service) => {
			service.rollbackAttributes();
		});
	}

	/**
	 * Save status page incident by validating mandatory fields
	 */
	@action
	saveIncident() {
		let { validations, hasDirtyAttributes, isNew } = this.statusIncident;
		if (validations.isValid && hasDirtyAttributes) {
			this.saveIncidentTask.perform();
		} else if (!isNew && validations.isValid) {
			this.saveIncidentTask.perform();
		}
	}

	/**
	 * on click of cancel button of modal
	 * Actions:
	 * 1. Roll back model attributes
	 * 2. Roll back status services to reset to default status
	 * 3. Close modal by callback function
	 */
	@action
	cancelModal() {
		this.rollbackAttributes();
		this.args.closeModal();
	}

	/**
	 * on click of close button of modal, roll back attributes
	 */
	@action
	onClose() {
		this.rollbackAttributes();
		this.args.closeModal();
		if (this.statusIncident) {
      this.args.closeDetailsModal();
		}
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
			selectedServices = selectedServices.filter(service => service.id !== model.id);
		}
		set(this, 'impactedServices', A([...selectedServices]));
		this.statusIncident.send('becomeDirty');
		this.disableSubmitBtn = false;
	}

	@action
	onServiceUpdateStatus() {
		this.disableSubmitBtn = false;
	}

	@action
	onUpdateModel(model, fieldName, value) {
		model[fieldName] = value;
		this.disableSubmitBtn = false;
	}

	/**
	 * Handles template selection.
	 * Updates the status incident title and description, and enables the submit button.
	 * @param {Object} selectedTemplate - The selected template containing title and description.
	 */
	@action
	onTemplateSelect(selectedTemplate) {
		this.statusIncident.set('title', selectedTemplate.title);
		this.statusIncident.set('description', selectedTemplate.description);
		this.disableSubmitBtn = false;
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

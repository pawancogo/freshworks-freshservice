import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed, action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { isPresent, isEmpty } from '@ember/utils';
import Evented from '@ember/object/evented';
import { A } from '@ember/array';

import DynamicNonFormSchemaFields from 'freshservice/Class/dynamic-non-form-schema-fields';
import PcrStorageService from 'freshservice/services/pcr-storage';

import { getChangeMatchingWindows } from 'freshservice/utils/modules/change/common';
import { conditionalLogger } from 'freshservice/utils/common';

import { ENTITY_CLOSED_STATUSES } from 'freshservice/constants/module-form';
import { MODULE_CONFIG, PLANNING_FIELD_TYPES } from 'freshservice/constants/changes/module-config';
import { CHANGE_MATCHING_WINDOW_PAYLOAD } from 'freshservice/constants/changes/new-change';

/**
 * @name ChangesService
 * @extends PcrStorageService
 * @description
 * - All Storage (local or session) related operations are inherited from 'PcrStorageService'
 * - This service will contain only minor type of handlings
 */

export default class ChangesService extends PcrStorageService.extend(Evented) {
	@service intl;
	@service fetch;
	@service store;
	@service moment;
	@service currentUser;
	@service currentAccount;
	@service moduleFields;

	@tracked isViewLoading = false;
	@tracked dynamicNFSFields;

	// planning fields with change lifecycle lock & mandate fields updated by lifecycle-handler class
	@tracked isCABApprovalLocked = false;
	@tracked fieldsToLockByLifecycle = [];
	@tracked fieldsToMandateByLifecycle = [];
	@tracked isDescLockedByCLC = false;

	@tracked planningFieldsList = []; // Used in lifecycle handler by CLC to lock/mandate planning fields
	@tracked maintenanceWindowField = [];

	@tracked nextPossibleStatusStates; // CLC
	@tracked updatedStatusStatesByBR;  // BR

	@tracked maintenanceWindows = []; // all maintenance windows for change list filter

	// Added to track Opened dropdown to close when hover card opens
	listDropdown = null;
	legacyHasUnSavedFilter = false;

	// To close other subject hover card while SPACE is pressed
	subjectCellCard = null;

	hasEmberChangeEnabled = true;

	ACC_ID = this.currentAccount.id;
	USER_ID = this.currentUser.userId;

	// it will set listDropdown when dropdown opens and destroy when dropdown closes.
	set listDropdownValue(dropdown) {
		this.listDropdown = dropdown;
	}

	get subjectCellCardComponentRef() {
		return this.subjectCellCard;
	}

	// it will set subjectCellCard when subject cell opens and destroy when it closes.
	set subjectCellCardComponentRef(subjectCellRef) {
		this.subjectCellCard = subjectCellRef;
	}

	constructor() {
		super(...arguments);
		super.setModuleConfig(MODULE_CONFIG);
	}

	// placeholder callback used in "tpcr/list" component for reload models flow
	updateHeaders() {}

	triggerChangeSaveFromMatchingWindows() {
		this.trigger('saveChangeFromMatchingWindows');
	}

	triggerHandleFormSubmitFailure(errorResponse) {
		this.trigger('handleFormSubmitFailure', errorResponse)
	}

	triggerChangeSaveFromAssetCollision() {
		this.trigger('saveChangeFromAssetCollision');
	}

	getChangeURL() {
		return `/a/changes/`;
	}

	// TODO: Remove this once all the accounts are migrated to ember for change
	// Test coverage is not planned for this method, since it is temporary.
	/* istanbul ignore next */
	migrateRecentTemplateToEmber() {
		try {
			let emberRecentTemplatesKey = 'storage:entity-templates';
			let emberRecentChangeTemplateAttribute = `change-template::${this.ACC_ID}::${this.USER_ID}`;
			let recentEntityTemplates = localStorage.getItem(emberRecentTemplatesKey);
			if (isPresent(recentEntityTemplates)) {
				let recentChangeTemplates = JSON.parse(recentEntityTemplates)[emberRecentChangeTemplateAttribute];
				let recentChangeTemplateLength = isPresent(recentChangeTemplates) && JSON.parse(recentChangeTemplates).length;
				if (recentChangeTemplateLength) {
					return;
				}
			}

			let existing = localStorage.getItem('recent-tmpl');
			if (isPresent(existing)) {
				existing = JSON.parse(existing);
				existing = typeof existing === 'string' ? JSON.parse(existing) : existing;
				if (Array.isArray(existing)) {

					if(!existing.length) {
						return;
					}

					// In legacy, we can have more than 3 recent templates where as in ember we are showing only top 3
					existing = existing.slice(0, 3);
					let emberVersionRTemplatesValue = recentEntityTemplates ? JSON.parse(recentEntityTemplates) : {};
					emberVersionRTemplatesValue[emberRecentChangeTemplateAttribute] = existing.map(e => e.toString());
					localStorage.setItem(emberRecentTemplatesKey, JSON.stringify(emberVersionRTemplatesValue));
				}
			}
		} catch (error) {
			conditionalLogger.error('[RecentTemplates] error :', error);
		}

	}

	constructD42AssetCollisionURL(modelSchema) {
		const d42ParamKeys = {
			devices: 'deviceIds',
			assets: 'assetIds',
			resources: 'resourceIds',
			business_services: 'businessappIds'
		};

		const d42QueryParams = [];
		Object.entries(d42ParamKeys).forEach(([param, key]) => {
			const ids = modelSchema[key] || [];
			if (ids.length) {
				d42QueryParams.push(`${param}=${ids.join(',')}`);
			}
		});

		return {
			hasCIs: d42QueryParams.length,
			paramsForCIs: d42QueryParams.join('&')
		};
	}

	async handleAssetCollision(modelSchema, moduleName, hasAssets, collisionUrl) {
		let d42AssetCollisionParams;
		if (this.currentAccount.isD42Enabled) {
			d42AssetCollisionParams = this.constructD42AssetCollisionURL(modelSchema);
			hasAssets = d42AssetCollisionParams.hasCIs;
		}

		let isChangeClosed = parseInt(modelSchema.status) === ENTITY_CLOSED_STATUSES[moduleName].closed;
		let plannedDatesNotEmpty = modelSchema.plannedStartDate && modelSchema.plannedEndDate;

		// Don't trigger detect asset collision API if change doesn't have any assets and change status is closed and planned dates are empty
		if (hasAssets && !isChangeClosed && plannedDatesNotEmpty) {
			let detectCollisionURL = this.intl.formatMessage(collisionUrl, {
				plannedStartDate:  this.moment.moment(modelSchema.plannedStartDate).locale('en').toISOString(),
				plannedEndDate:  this.moment.moment(modelSchema.plannedEndDate).locale('en').toISOString(),
				assetIds: modelSchema.assets?.map(({ display_id }) => display_id).join(","),
				changeId: modelSchema.displayId
			});

			if(modelSchema.isNew && this.currentAccount.isD42Enabled) {
				detectCollisionURL += `&${d42AssetCollisionParams.paramsForCIs}`;
			}
			let assetCollisionResult = await this.fetch.request(detectCollisionURL)
											.catch((error) => {
												throw error;
											});
			if (assetCollisionResult.collision) {
				assetCollisionResult['changeURL'] = this.getChangeURL();
				return assetCollisionResult;
			} else {
				return;
			}
		} else {
			return;
		}
	}

	handleMaintenanceWindowField(formSchema) {
		// Set hint for maintenance window whenever value is updated as this would update planning field dates
		this.setMaintenanceWindowHintComponent(formSchema);
	}

	setMaintenanceWindowHintComponent(formSchema) {
		const fieldsArray = ['change_window_id', 'planned_start_date', 'planned_end_date'];
		const [
			plannedStartDate, plannedEndDate, maintenanceWindow
		] = formSchema.fields.filter(({ name }) => fieldsArray.includes(name));

		if (maintenanceWindow) {
			maintenanceWindow.hint = {
				helpText: maintenanceWindow.hint?.helpText,
				planningFieldUpdateHint: this.intl.t('fs.changes.planned_dates_updated_msg', {planned_start_date: plannedStartDate?.label, planned_end_date: plannedEndDate?.label}),
				showPlanningFieldUpdateHint: false
			}
		}
	}

	@(task(function* (currentChange, failureCb) {
		const { matchingWindows } = yield getChangeMatchingWindows({
			model: currentChange,
			currentAccount: this.currentAccount,
			fetchService: this.fetch,
			handleFormSubmitFailure: failureCb,
			isDetailsPage: true
		});

		return matchingWindows
	}).drop()) loadMatchingWindowsTask;

	@task(function* () {
		yield this.fetch.request('change_windows?type=maintenance_window')
		.then((response) => {
				this.maintenanceWindows = response?.maintenance_windows;
		})
		.catch(() => {
			/* eslint-disable no-console */
			console.error('Failed to fetch maintenance windows');
		})
	}).drop()
	fetchAllMaintenanceWindows;

	@action
	async fetchMatchingWindowInfo(modelSchema, associatedAssets) {
		let assets = associatedAssets?.map(({ asset_id }) => parseInt(asset_id)) || [];

		let formFieldHash = this.moduleFields.changeFormFieldHash || {}; // Contains the current workspace fields
		let changePayload = CHANGE_MATCHING_WINDOW_PAYLOAD(modelSchema, this.currentAccount.id, assets, formFieldHash, this.currentAccount.isD42Enabled);

		if(this.currentAccount.isMultiWorkspaceMode) {
			changePayload['workspace_id'] = modelSchema.workspaceId
		}

		try {
			let matchingWindow = await this.fetch.request('change_windows/matching_windows', {
				method: 'POST',
				body: {
					itil_change: changePayload,
					type: "blackout_events",
					source: "ember"
				}
			})

			return matchingWindow;

		} catch (errorResponse) {
			this.triggerHandleFormSubmitFailure(errorResponse, 'FETCH_SERVICE_CALL');
		}

	}

	// eslint-disable-next-line ember/require-computed-property-dependencies
	@computed('moduleFields.moduleFieldsUpdated')
	get planningFields() {
		const changeFormFields = this.moduleFields.changeFormFields || [];
		return changeFormFields.filter(
			({ fieldType }) => PLANNING_FIELD_TYPES.includes(fieldType)
		);
	}
	set planningFields(_value) { throw new Error('Set operation not supported');} // To avoid accidental sets

	/* -------------------------------------------------------------------------- */
	/**
	 * @name getDynamicNFSFieldValue
	 * @description
	 * - Used for BR condition to check value presence.
	 * - Get value method to be passed in during the above instantiation of DynamicNonFormSchemaFields class
	 * @param {object} model
	 * @param {string} nfsFieldName - ex: 'change_reason' | 'customFields.cfp_global_custom_planning_field_1' | 'change_window_id'
	 * @returns value of the field
	 */
	getDynamicNFSFieldValue(model, nfsFieldName) {
		// Safe replace to cover planning fields
		// Ex: 'customFields.cfp_global_custom_planning_field_1' --> 'cf_cfp_global_custom_planning_field_1'
		// Ex: 'change_reason' --> 'change_reason'
		// Ex: 'change_window_id' --> 'change_window_id'
		const fieldName = nfsFieldName.replace('customFields.', 'cf_');
		const nfsField = this.dynamicNFSFields.fields[fieldName];
		const { stateType, modelPropertyPath } = nfsField;

		const getPlanningFieldValue = (_nfsFieldName) => {
			let fieldNameInStore = _nfsFieldName.replace('customFields.', '');

			// Planning fields that are present in the store with `changeId` associated in each,
			// are the actual valid committed ones and not dirty records
			// (suited for `evaluate_on='current_entity'` type)
			const savedPlanningField = this.store
				.peekAll('change-planning-field')
				.find(({ changeId, name }) => changeId === model.displayId && name === fieldNameInStore);


			// If planning field content contains image alone, `descriptionText` will be empty, so set `null` explicitly to bypass BR custom error (FS-185091)
			if(isEmpty(savedPlanningField?.descriptionText) && isPresent(savedPlanningField?.description)) return 'null';

			return savedPlanningField?.descriptionText || '';
		};

		const getValueFromModel = (_model, _modelPropertyPath) => _model[_modelPropertyPath] || '';

		// 1. Planning fields ?
		if (stateType === 'change-planning-field') {
			return getPlanningFieldValue(nfsFieldName);
		}
		// 2. Maintenance window ?
		else if(stateType === 'maintenance-window') {
			return getValueFromModel(model, modelPropertyPath);
		}
	}

	/**
	 * Attaches the planning to the model
	 * @param {*} model 
	 */
	attachPlanningFieldsToModel(model) {
		const removeInvalid = (planningFields, validPlanningFieldNames) => {
			let key, planningFieldModel;
			for ([key, planningFieldModel] of Object.entries(planningFields)) {
				if (key === 'custom_fields') {
					removeInvalid(planningFieldModel, validPlanningFieldNames);
				} else {
					if (!validPlanningFieldNames.includes(key)) {
						this.store.unloadRecord(planningFieldModel);
						delete planningFields[key];
					}
				}
			}
		};

		const modelPlanningFields = model.planningFields;
		const changeFormFields = this.moduleFields.changeFormFields || []; // Contains the current workspace fields

		const validPlanningFieldNames = changeFormFields
		.filter(({ fieldType  }) => PLANNING_FIELD_TYPES.includes(fieldType))
		.map(({ defaultField, name }) => defaultField ? name : name.replace('cf_', ''));

		// find and remove invalid planning fields from model
		removeInvalid(modelPlanningFields, validPlanningFieldNames);

		// This will make planningFields attribute to be present in changedAttributes which is used inside serialize() method of ember
		set(model, 'planningFields', modelPlanningFields);
	}

	/**
	 * Prefill the planning fields data to the model
	 * @param {*} model 
	 * @param {*} templateModelData 
	 */
	prefillPlanningFieldsToModel(model, templateModelData) {
		this.unloadPlanningFields(); // This will unload the old Model planning Fields from store

		if (model && templateModelData) {
			const _copyPlanningFieldsToModel = async (model, planningFieldsData, areCustomPlanningFields) => {
				if (planningFieldsData) {
					let key, planningFieldHash;

					for ([key, planningFieldHash] of Object.entries(planningFieldsData)) {
						const { description, attachments } = planningFieldHash;
						if (key === 'custom_fields') {
							_copyPlanningFieldsToModel(model, planningFieldHash, true);
						} else {
							const planningFieldModel = this.store.createRecord('change-planning-field', {
								description: description
							});

							if (attachments.length) {

								// We need to manually push the attachments to store so that they can be retrieved via peek record from frontend/app/components/form-fields/rich-text-with-inline-attachments/component.js
								await this.store.pushPayload({'attachments': attachments});

								planningFieldModel.sharedAttachmentIds = A(attachments.map((attachment) => attachment.id));
							}

							/*
								Key for
								Default Fields --> planningFields.field_name
								Custom Fields --> planningFields.custom_fields.field_name
							*/
							model.set(`planningFields.${areCustomPlanningFields ? `custom_fields.${key}` : key}`, planningFieldModel);
						}
					}
				}
			};

			_copyPlanningFieldsToModel(model, templateModelData.planningFields, false);
		}
	}

	unloadPlanningFields() {
		let changePlanningFields = this.store.peekAll('change-planning-field');
		changePlanningFields.forEach(planningFieldModel => planningFieldModel.isNew && planningFieldModel.unloadRecord());
	}

	/**
	 * - Generic setup for fields that are not part of the form schema,
	 * but needs participation in BR & CLC
	 * - Expects getValue method to be passed as constructor param, as it is module specific.
	 * - This may be used inside BR condition to check is_empty/is_not_empty case
	 * -- Ex: In change details, planning fields are to be looked from store only as
	 * 	  they are not part of modelSchema
	 *
	 * Ex. Planning fields, maintenance window, etc.can be handled using this
	 */
	dynamicNFSFields = new DynamicNonFormSchemaFields({
		getDynamicNFSFieldValue: this.getDynamicNFSFieldValue.bind(this)
	});

	/* -------------------------------------------------------------------------- */

	resetStates() {
		this.isCABApprovalLocked = false;
		this.fieldsToLockByLifecycle = [];
		this.fieldsToMandateByLifecycle = [];
		this.updatedStatusStatesByBR = undefined;
		this.nextPossibleStatusStates = undefined;
		this.planningFieldsList = [];
		this.isDescLockedByCLC = false;
		this.maintenanceWindowField = [];
	}
}

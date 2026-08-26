import { A } from '@ember/array';
import { run } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { isPresent } from '@ember/utils';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { validator } from 'ember-cp-validations';
import { inject as service } from '@ember/service';
import { buildValidations } from 'ember-cp-validations';

import BaseComponent from 'freshservice/components/app-components/native-integrations/time-entry-apps/base/component';

import { RESTORE_TIMEOUT } from 'freshservice/constants/common/tasks';
import { TIME_DURATION_REGEX } from 'freshservice/constants/app-constants';
import { MarketplaceConstants, isMkpSupported } from 'freshservice/constants/marketplace-util';
import { fetchAgents } from 'freshservice/constants/common/form-callbacks/common';
import { COMMON_FIELDS_VALIDATORS } from 'freshservice/constants/common/validator';
import TIME_ENTRY_CALLBACK from 'freshservice/constants/common/form-callbacks/time-entry';
import { MODULE_CONFIG, TIME_ENTRY_FIELD_MAP } from 'freshservice/constants/common/time-entries';

import TimeUtil from 'freshservice/utils/time-util';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import populateValidations from 'freshservice/utils/populate-validations';
import { focusOnErrorField } from 'freshservice/utils/form-field-utils/common';
import { handleFormSubmitFailure } from 'freshservice/utils/form-field-utils/common';

export default class AppComponentsTcprCommonTimeEntriesFormComponent extends BaseComponent {

	@tracked timeEntryModel = this.hasTimeEntryModel;
	@tracked timeSpentBeforeEdit = 0;
	@tracked nativeApps = A([]);
	
	hintConfig = {
		'time_spent': 'app-components/tcpr-common/time-entries/form/time-spent-hint'
	};

	@service intl;
	@service store;
	@service fetch;
	@service timeEntry;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service marketplaceAdapter;
	@service('agents-groups') agentsGroupsService;
	@service('native-integration') nativeAppService;

	get model() {
		return this.args.model;
	}

	get parentModule() {
		return this.args.parentModule;
	}

	get isContentLoaded() {
		return this.args.isContentLoaded;
	}

	get renderNativeApps() {
		return !this.args.disableActions && this.nativeApps.length;
	}

	get taskSearchApi() {
		return `${this.fetch.host}${this.parentModule}/${this.model.id}/tasks?filter=autocomplete`; // ex: `/api/_/tickets/:id/tasks?filter=autocomplete`
	}

	get modalToggle() {
		return this.args.modalToggle;
	}

	get hasTimeEntryModel() {
		return this.args.timeEntryModel;
	}

	get closeCallback() {
		return this.args.closeCallback;
	}

	get getDefaultBillableValue() {
		const billableField = this.timeEntryFields.find((f) => f.name == 'billable');
		let billableValue = true;

		if (billableField.fieldOptions.default_value) {
			billableValue = JSON.parse(billableField.fieldOptions.default_value)
		} 

		if(isMkpSupported(this.parentModule) && isPresent(this.args.page)) {
			if (this.marketplaceAdapter.interfaceFormProperties[this.args.page]['makeNonBillable-defaultApp']) {
				billableValue = false;
			}
		}

		return billableValue;
	}

	get formOptions() {
		return {
			firstOption: '00:00',
			lastOption: '00:00',
			step: '00:15',
			twentyFourHrFormat: this.currentUser.timeFormat === '24h'
		}
	}

	get formFieldsHash() {
		return this.timeEntryFields.reduce((result, field) => { 
			result[field.name] = field; 
			return result
		}, {});
	}

	get submitBtnText() {
		if(this.hasTimeEntryModel) {
			return this.intl.t('fs.common.update');
		} else if (this.timeEntryModel.timeSpent) {
			return this.intl.t('fs.common.save');
		} else {
			return this.intl.t('fs.common.time_entries.start_timer');
		}
	}

	constructor() {
		super(...arguments);

		this.loadFormDependencies.perform();
		this.loadNativeApps.perform();
	}

	@(task(function* () {
		yield this.args.loadTimeEntryDependencies?.perform();

		this.timeEntryFields = this.store.peekAll(`${MODULE_CONFIG.module}FormField`);
		yield this.agentsGroupsService.taskInstance;

		if (!this.hasTimeEntryModel) {
			this.timeEntryModel = this.store.createRecord('time-entry', {
				agentId: this.currentUser.userId,
				executedAt: new Date(),
				billable: this.getDefaultBillableValue
			});
		} else {
			this.timeSpentBeforeEdit = TimeUtil.getSecondsFromTimeString(this.timeEntryModel.timeSpent);

			if (!this.timeEntryModel.isFullyLoaded) {
				yield this.store.findRecord('time-entry', this.timeEntryModel.id, {
					adapterOptions: {
						parentModule: this.parentModule,
						parentModuleId: this.model.id,
					}, reload: true
				});
			}
		}

		this.generateFormSchema();

		this.setValidations();

	}).drop()) loadFormDependencies;

	@(task(function* () {
		/*add fix for quick actions */
		/*if apps are null then load native apps again */
		if (!this.args?.nativeApps?.length ?? 0) {
			this.nativeApps = yield this.nativeAppService.installedApps;
		}
		else {
			this.nativeApps = this.args.nativeApps;
		}
	}).drop()) loadNativeApps;

	generateFormSchema() {
		let fields = this.timeEntryFields;

		if (fields) {
			const options = {
				defaultFieldMap: TIME_ENTRY_FIELD_MAP,
				taskSearchApi: this.taskSearchApi,
				isEdit: this.hasTimeEntryModel,
				ignoreTaskField: (this.hasTimeEntryModel && !this.hasTimeEntryModel.taskId),
				shouldUsePosition: true,
				disableActions: this.args.disableActions
			}

			this.formSchema = fieldsBuilder(
				fields,
				this.intl,
				this.currentAccount,
				this.currentUser,
				this.agentsGroupsService,
				null,
				TIME_ENTRY_CALLBACK.bind(null, options)
			);
			this.formSchema.formOptions = this.formOptions;
		}
	}

	@action
	setFocusToTimeSpentField() {
		run.next(() => {
			if (this.hasTimeEntryModel) {
				this.timeEntryModel.timeSpent = TimeUtil.getTimeStringFromSeconds(this.timeEntryModel.timeSpentInSecs);
			}

			let timeSpentFieldEl = document.querySelector('[name="time-entry[timeSpent]"]');
			timeSpentFieldEl && timeSpentFieldEl.focus();
		})
	}

	setValidations() {
		let validationsJSON = populateValidations(this.formSchema.fields, {
			camelize: true,
			disableCamelizeForCustomFields: true,
			customValidator: COMMON_FIELDS_VALIDATORS
		});

		validationsJSON.timeSpent.push(validator('format', {
			messageKey: 'fs.validation.invalid_time_duration_format',
			allowBlank: true,
			regex: TIME_DURATION_REGEX
		}));

		let Validations = buildValidations(validationsJSON);

		this.timeEntryModel.reopen(Validations);
	}

	@(task(function* (timeEntryModel) {
		let appStatus = null;
		try {
			let { validations } = yield timeEntryModel.validate();
			const status = yield this.handleValidate();

			if (timeEntryModel.hasDirtyAttributes && validations.isValid && status) {
				let successMsg;

				if (this.hasTimeEntryModel && status) {

					const updateTimeEntryResponse = yield timeEntryModel.save({
						adapterOptions: {
							parentModule: this.parentModule,
							parentModuleId: this.model.id
						}
					});

					appStatus = yield this.saveNativeAppsOnUpdate(updateTimeEntryResponse);
					appStatus = yield Promise.all(appStatus);
					const timeSpentAfterEdit = TimeUtil.getSecondsFromTimeString(timeEntryModel.timeSpent);
					this.args.formSuccessCallback?.(timeSpentAfterEdit - this.timeSpentBeforeEdit);

					successMsg = this.intl.t('fs.common.time_entries.update_success_msg');
					successMsg = `${successMsg}  ${appStatus.length ? this.intl.t('fs.ams.rules.form.for') + ' ' + appStatus.join(', ') : ''}`;
					
					if(isMkpSupported(this.parentModule) && isPresent(this.args.page)) {
						let eventData = this.args.getEventData(updateTimeEntryResponse, this.model.id, this.moment);
						this.marketplaceAdapter.publishEvent({ 
							type: MarketplaceConstants.eventMap[this.args.page]['timerUpdate'], 
							data: eventData
						});
					}
				
				} else {

					let time_entry = yield this.args.createTimeEntryCB(timeEntryModel);
					appStatus = yield this.saveNativeAppsOnCreate(time_entry);
					appStatus = yield Promise.all(appStatus);
					successMsg = this.intl.t('fs.common.time_entries.create_success_msg');
					successMsg = `${successMsg} ${appStatus.length ? this.intl.t('fs.ams.rules.form.for') + ' ' + appStatus.join(', ') : ''}`;
				}

				this.closeAction();
				this.flashMessages.success(successMsg, { timeout: RESTORE_TIMEOUT });
			} else {
				run.later(() => focusOnErrorField());
			}
		} catch (errorResponse) {
			this.closeAction();
			handleFormSubmitFailure(this.flashMessages, this.intl, errorResponse, this.formFieldsHash);
		}
	}).drop()) handleSubmit;

	@action
	reCalculateAgentOptions(taskOwnerId) {
		const agentAllChoices = fetchAgents({ agentsGroups: this.agentsGroupsService });

		if (taskOwnerId) {
			return A(agentAllChoices).filterBy('id', taskOwnerId.toString());
		} else {
			return agentAllChoices;
		}
	}

	@action
	onFieldChange(model, prop, value) {
		const propIdentifier = {
			'agentId': () => {
				set(model, prop, parseInt(value));
			},
			'task': () => {
				this.store.pushPayload({ 'task': value });
				const taskRef = this.store.peekRecord('task', value.id);
				if (value.id != model.taskId) {
					set(model, 'taskId', value.id);
					// since task is an autocomplete field, setting 'task' with hash and manually setting 'taskId' to send to backend
					set(model, prop, taskRef);
					this.updateTaskInNativeApps();

					const newAgentChoices = this.reCalculateAgentOptions(taskRef.ownerId);
					set(A(this.formSchema.fields).findBy('name', 'agent_id'), 'getChoices', newAgentChoices);

					if (taskRef.ownerId) {
						set(model, 'agentId', taskRef.ownerId);
					} else {
						set(model, 'agentId', this.currentUser.userId);
					}
				}
			},
			'default': () => {
				set(model, prop, value);
			}
		};

		(propIdentifier[prop] || propIdentifier['default'])()
	}

	@action

	closeAction() {
		if (this.timeEntryModel.isNew) {
			this.timeEntryModel.unloadRecord();
		} else {
			this.timeEntryModel.rollbackAttributes();
		}
		document.querySelector(this.args.modalTriggerId)?.focus();
		this.closeCallback();
	}
}
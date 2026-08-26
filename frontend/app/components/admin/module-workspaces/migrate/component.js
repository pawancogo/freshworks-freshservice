import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import EmberObject, { action, set } from '@ember/object';
import { isEmpty } from '@ember/utils';
import { A } from '@ember/array';
import { task, didCancel } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { API_URLS } from 'freshservice/constants/workspace/common';
import { jsonStringify } from 'freshservice/utils/common';
import {
	MIGRATION_STATUS_CONSTANTS,
	CONDITION_OPERATORS,
	SYNC_HISTORY_LABEL_MAPS,
	SYNC_PAGE_MAPPING_TICKETS,
	SYNC_PAGE_MAPPING_TASK,
	TABS,
	PRIMARY_WORKSPACE_ID,
	MIGRATION_STATUS_POLL_TIME,
	PROGRESS_BAR_OPTIONS,
	MAX_MIGRATE_LIMIT,
	FIELD_NAMES, TABLE_HEADERS,
	MOVE_ITEM_OPTIONS,
	MOVE_TICKETS,
	MOVE_TASKS,
	FIELDS_DEPENDING_ON_WORKSPACE,
	VALIDATION_ERROR_CODES,
	INVISIBLE_FIELDS
} from 'freshservice/constants/workspace/migrate';
import { INCIDENT, MAJOR_INCIDENT } from 'freshservice/constants/ticket';
import {
	FIELD_NAME_TO_PATH_MAP,
} from 'freshservice/constants/common/autocomplete_field_map';
import {
	getTranslationKeyForOperator
} from 'freshservice/utils/modules/workspaces/migrate-utils';
import { tableHeadersBuilder } from 'freshservice/utils/ember-table-utils';
import { TABLE_CONFIG } from 'freshservice/constants/workspace/migration-history-table';
import { getAutocompleteSearchUrl } from 'freshservice/utils/workspace';
import { generateFibonacciCurveFn } from 'freshservice/utils/simple-poll/curves';

/**
 * Processes the filter API data and transforms it into a desired format.
 * @param {Array} response - The API response data to be processed.
 * @returns {Array} - The processed data in the desired format.
 */
function processFilterAPIData(response = []) {
	return response.filter(c => !INVISIBLE_FIELDS.includes(c.dom_type)).reduce((acc, curr) => {
		let choice = {};
		choice.text = curr.label;
		choice.value = curr.name;
		choice.fieldType = curr.field_type;
		choice.domType = curr.dom_type;
		if (curr.lookup_config) {
			choice.lookup_config = curr.lookup_config;
		}
		if (curr.dom_type === 'requester') {
			choice.domType = 'dropdown_blank';
		}
		if (curr.dom_type === 'checkbox') {
			choice.options = [
				{
					id: true,
					name: true
				}, {
					id: false,
					name: false
				}];
		}
		if (choice.domType === 'dropdown' || choice.domType === 'dropdown_blank') {
			// choices is sent as key value pair { choice: value, choice2: value }. Converting this to array
			choice.options = Object.entries(curr.choices).reduce((acc, curr) => {
				return [
					...acc, {
						id: curr[0],
						name: curr[1],
					}];
			}, []);
		}
		if(curr.dom_type === 'date') {
			choice.isFutureDateDisabled = curr.isFutureDateDisabled;
		}
		return [...acc, choice];
	}, []);
}

const MOVE_TICKETS_TABS = {
	MAP_AGENT_GROUPS: 0,
	SET_CONDITIONS: 1,
	MOVED_TICKETS_HISTORY: 2,
}

const FieldValueMapping = [
	{	
		name: FIELD_NAMES.TICKET_TYPE, 
		values: ['Service Request']
	}, 
	{
		name: FIELD_NAMES.STATUS, 
		values: ['4', '5']
	}];

export default class AdminModuleWorkspacesMigrateComponent extends Component {
	@service intl;
	@service currentAccount;
	@service currentUser;
	@service store;
	@service fetch;
	@service simplePoll;
	@service router;
	@service flashMessages;
	@service moduleFields;
	@service('agents-groups') agentsGroupsService;

	@tracked targetWorkspaces;
	@tracked sourceWorkspaces;
	@tracked targetWorkspace = null;
	@tracked sourceWorkspace = this.sourceWorkspaces[0];
	@tracked allTicketMeta;
	@tracked allTaskMeta;
	@tracked allGroups;
	@tracked isRuleAddDisabled = true;
	@tracked fields = A([]);
	@tracked selectedFieldIds = {};
	@tracked ruleNameInitiallyOpened;
	@tracked ruleConditionInitiallyOpened = false;
	@tracked nameRemainingChoices;
	@tracked conditionRemainingChoices;
	@tracked currentTab = 0;
	@tracked selectedKeyChoice = null;
	@tracked formData;
	@tracked filterResult = null;
	@tracked showMigrationStatus = false;
	@tracked currentSyncStatus;
	@tracked isFieldsMissingModalOpen = false;
	@tracked confirmMigrationModalOpen = false;
	@tracked isAddMappingModalOpen = false;
	@tracked rows;
	@tracked pollInstance = null;
	@tracked isInitiallyOpen;
	@tracked showIncidentNotEnabledWarning = false;
	@tracked moveItemObj = {
		item_type: MOVE_TICKETS,
	};
	@tracked isMoveTaskModalOpen;
	// first time task fetch from redis cache
	@tracked isTaskSavedConditionsFetched = false;

	// temporarily cache between type switches
	@tracked cachedTaskData;
	@tracked cachedTicketsData;

	progressbarOptions = PROGRESS_BAR_OPTIONS;
	syncPageMappingTickets = SYNC_PAGE_MAPPING_TICKETS;
	syncPageMappingTasks = SYNC_PAGE_MAPPING_TASK;
	maxMigrateLimit = MAX_MIGRATE_LIMIT;
	tabs = TABS;
	tableHeaders = TABLE_HEADERS.map((header) => ({...header, label: this.intl.t(header.label)}));
	moveItemOptions = MOVE_ITEM_OPTIONS.map((item) => ({...item, label: this.intl.t(item.label)}));

	get breadcrumbs() {
		let items = [];
		items.push({
			title: this.intl.t("fs.workspaces.manage_workspaces"),
			testId: "go-to-workspaces",
			linkToPjax: {
				transitionTo: {
					name: "admin.workspaces.index",
				}
			}
		})
		if(this.currentAccount.hasTempFeature('organize_workspace') || this.currentAccount.hasTempFeature('ws_configs_migration')) {
			items.push({
				title: this.intl.t("fs.workspaces.migrate.organize_workspaces"),
				testId: "organize-workspaces",
				linkToPjax: {
					transitionTo: {
						name: "admin.workspaces.migrate.index",
					}
				}
			})
		}
		items.push({
			title: this.intl.t("fs.workspaces.migrate.move_items_label"),
			testId: "migrate-move-items-label"
		})
		return items;
	}

	get disableTabs() {
		return this.fetchWorkspaces.isRunning || this.fetchTicketMetaTask.isRunning ||
		this.doApplyFilters.isRunning || this.doProceed.isRunning || this.fetchMigrationHistory.isRunning ||
		this.preValidateFields.isRunning || this.fetchMigrationStatus.isRunning || this.fetchSavedConditions.isRunning;
	}

	get showSetConditionsLoading() {
		return this.fetchTicketMetaTask.isRunning || this.fetchSavedConditions.isRunning;
	}

	get showStatusFetchingLoader() {
		return this.fetchMigrationStatus.isRunning && this.fetchMigrationStatus.performCount === 1;
	}

	tableConfig = {};
	tableMeta = {};
	columns = tableHeadersBuilder({
		headers: this.tableHeaders,
		tableConfig: TABLE_CONFIG,
		checkboxColumn: false,
		fixedColsDragHandleColumn: {},
		service: {},
	});

	@task(function* () {
		this.agentsGroupsService.taskInstance.then(() => true);
		const workspaceModel = A(this.currentUser.getPrivilegedWorkspaces('view_admin'));
		const _sourceWorkspace = workspaceModel.findBy('primary', true);
		this.targetWorkspaces = A(workspaceModel.filterBy('primary', false)).sortBy('createdAt');
		this.sourceWorkspaces = [_sourceWorkspace];
		yield workspaceModel;
	}).drop()
	fetchWorkspaces;

	@task(function* () {
		const ticketResults = yield this.fetch.request(this.intl.formatMessage(API_URLS.FILTER_COMPONENT_SOURCE, {
			workspaceId: + (this.sourceWorkspace.get('id') || PRIMARY_WORKSPACE_ID),
			module: 'ticket'
		}), {
			method: 'GET'
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

		const taskResults = yield this.fetch.request(this.intl.formatMessage(API_URLS.FILTER_COMPONENT_SOURCE, {
			workspaceId: + (this.sourceWorkspace.get('id') || PRIMARY_WORKSPACE_ID),
			module: 'task'
		}), {
			method: 'GET'
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

		const ticketsFields = ticketResults?.find((field) => field.name === 'ticket') || {
			choices: []
		};
		const taskFields = taskResults?.find((field) => field.name === 'task') || {
			choices: []
		};

		const createdAtField = {
			name: FIELD_NAMES.CREATED_AT,
			label: this.intl.t('fs.applications.detail.created_at'),
			field_type: 'default_date',
			dom_type: 'date',
			module_name: 'ticket',
			choices: {},
			isFutureDateDisabled: true
		}

		// created at is not sent in api but needed
		ticketsFields.choices.push({
			...createdAtField,
			choices: {},
			module_name: 'ticket'
		});
		// created at field for task module
		taskFields.choices.push({
			...createdAtField,
			choices: {},
			module_name: 'task'
		});

		// tags is not sent in API, only needed in ticket filter
		ticketsFields.choices.push({
			name: FIELD_NAMES.TAGS,
			label: this.intl.t('fs.common.export_fields.ticket_fields.tags'),
			field_type: 'default_tags',
			dom_type: 'dropdown_blank',
			module_name: 'ticket',
			choices: {}
		});

		this.allTicketMeta = processFilterAPIData(ticketsFields.choices);
		this.allTaskMeta = processFilterAPIData(taskFields.choices);
		this.setRemainingNameChoices();
		this.setRemainingConditionChoices();
	}).drop()
	fetchTicketMetaTask;

	// dump state to b.e
	/**
	 * Prepares the payload for saving fields and form data.
	 *
	 * @param {Array} fields - The array of fields to be saved.
	 * @param {Object} formData - The form data object.
	 * @returns {Array} - The prepared payload for saving.
	 */
	prepareSavePayload(fields, formData) {
		return fields.map((field, index) => {
			const {conditionName, conditionalField, fieldName, url} = field;
			return {
				value: formData[`field_${index}`],
				conditionName,
				conditionalField,
				fieldName,
				url
			}
		});
	}

	prepareFieldObject({conditionName, conditionalField, fieldName, url}, module = 'ticket') {
		const selectedConditionChoice = [{
			text: this.intl.t(getTranslationKeyForOperator(conditionName)),
			value: conditionName
		}];
		const meta = module === 'task' ? this.allTaskMeta : this.allTicketMeta;
		const selectedFieldChoice = [...meta.filter((choice) => choice.value === fieldName)].map((choice) => ({
			...choice,
			text: this.getFieldChoiceText(choice)
		}));

		return {
			conditionName,
			conditionalField,
			fieldName,
			isIncompleteField: false,
			showConditionModifiedWarning: false,
			selectedConditionChoice,
			selectedFieldChoice,
			url
		}
	}

	processSavedResult(result = {}) {
		const targetWorkspace = result.target_workspace_id ? this.store.peekRecord('workspace', result.target_workspace_id) : null;
		if(targetWorkspace) {
			this.setTargetWorkspace(targetWorkspace);
		}
		if(result.conditions) {
			result.conditions.forEach((condition, index) => {
				const {value, ...otherFields} = condition || {};
				this.formData[`field_${index}`] = value;
				this.fields[index] = this.prepareFieldObject(otherFields, result.module);
			});
		}
	}

	@task(function* (module = 'ticket') {
		this.isInitiallyOpen = false;
		let result;
		try {
			result = yield this.fetch.request(this.intl.formatMessage(API_URLS.FILTER_CONDITION, {
				module
			}), {
				method: 'GET',
			});
		}
		catch(e) {
			this.flashMessages.danger(e.message);
		}

		this.resetSetConditionsForm();
		this.processSavedResult(result);

		// show validation error if present or show count otherwise. Same as apply.
		if(result?.conditions?.length > 0) {
			yield this.onClickApplyFilter();
		}
		yield result;
	}).drop()
	fetchSavedConditions;

	/**
	 * Maps the field name to its corresponding value object.
	 *
	 * @param {string} fieldName - The name of the field.
	 * @param {object} valueObj - The value object associated with the field.
	 * @returns {string|object} - The mapped value based on the field name.
	 */
	fieldToMap(fieldName, valueObj) {
		switch(fieldName) {
			case FIELD_NAMES.RESPONDER_ID:
			case FIELD_NAMES.OWNER_ID:
				return String(valueObj.user_id);
			case FIELD_NAMES.GROUP_ID:
				return String(valueObj.id);
			case FIELD_NAMES.DEPARTMENT_ID:
				return String(valueObj.id);
			case FIELD_NAMES.REQUESTER_ID:
				return {
					'id': valueObj.id,
					'name': valueObj.value,
				}
			case FIELD_NAMES.TAGS:
				return String(valueObj.value);
			default: {
				if(typeof valueObj === 'string') {
					return valueObj;
				}
				return valueObj.id || valueObj.value;
			}
		}
	}

	get isMoveTask() {
		return this.moveItemObj?.item_type === MOVE_TASKS;
	}

	get moveItemType() {
		return this.isMoveTask ? 'task' : 'ticket';
	}

	get moveItemTypeStringKey() {
		return this.isMoveTask ? 'fs.modules.Tasks' : 'fs.modules.Tickets';
	}

	get itemFieldsLabelKey() {
		return this.isMoveTask ? 'fs.workspaces.migrate.task_fields' : 'fs.oncall_schedule.ep.show.condition.ticket_fields';
	}

	prepareFilterPayload(fields, formData, sourceWorkspaceId) {
		let isStatusFieldPresent = false;
		let isTypeFieldPresent = false
		let isParentTypePresent = false;
		const payload = fields.reduce((acc, curr, index) => {
			let value = formData[`field_${index}`];
			let selectedFieldChoice = curr?.selectedFieldChoice[0];

			if(curr.fieldName === FIELD_NAMES.STATUS) {
				isStatusFieldPresent = true;
			}
			else if(curr.fieldName === FIELD_NAMES.TICKET_TYPE) {
				isTypeFieldPresent = true;
			}
			else if(curr.fieldName === FIELD_NAMES.PARENT_TYPE) {
				isParentTypePresent = true;
			}

			if(curr.conditionalField === 'autocomplete' || curr.conditionalField === 'choicelist') {
				if(Array.isArray(value)) {
					value = value.map((v) => this.fieldToMap(curr.fieldName, v));
				} else {
					value = this.fieldToMap(curr.fieldName, value);
					if([...Object.keys(FIELD_NAME_TO_PATH_MAP)].includes(curr.fieldName)) {
						value = [value];
					}
				}
			}

			const type = selectedFieldChoice?.fieldType?.startsWith('default') ? 'default' : 'custom_field';
			const val = {
				'value': value,
				'condition': curr.fieldName,
				'operator': curr.conditionName,
				'type': type,
			};
			if(curr.datasource) {
				val.datasource = curr.datasource;
			}
			return [...acc, val];
		}, [
			{
				'value': sourceWorkspaceId,
				'condition': FIELD_NAMES.WORKSPACE_ID,
				'operator': 'is',
				'type': 'default',
			}]);

		// b.e API requirement
		// for tasks, if restrict_open_mig is enabled send default status
		// else send no statuses
		const shouldSendDefaultStatus = !isStatusFieldPresent && (this.isMoveTask ? this.currentAccount.hasTempFeature('restrict_open_mig') : true);
		// add status filter if not present, backend needs this for now
		if (shouldSendDefaultStatus) {
			const metaData = this.isMoveTask ? this.allTaskMeta : this.allTicketMeta;
			const statusFieldValues = metaData.find(
					(choice) => choice.value === FIELD_NAMES.STATUS)?.options || [];
			payload.push({
				'value': statusFieldValues.map((value) => String(value.id)),
				'condition': FIELD_NAMES.STATUS,
				'operator': 'is_in',
				'type': 'default',
			});
		}

		if(!isTypeFieldPresent && !this.isMoveTask) {
			const typeFieldValues = this.allTicketMeta.find(
					(choice) => choice.value === FIELD_NAMES.TICKET_TYPE)?.options || [];
			const values = typeFieldValues.filter((fieldValue) => {
				if(!this.isShowMajorIncidentOption()) {
					return fieldValue.id !== MAJOR_INCIDENT;
				}
				return true;
			});
			payload.push({
				'value': values.map((value) => String(value.id)),
				'condition': FIELD_NAMES.TICKET_TYPE,
				'operator': 'is_in',
				'type': 'default',
			});
		}

		if(this.isMoveTask && !isParentTypePresent) {
			payload.push({
				'value': ["0"],
				'condition': FIELD_NAMES.PARENT_TYPE,
				'operator': 'is_in',
				'type': 'default'
			});
		}

		return payload;
	}

	cacheTemporaryData(body = {}, saveToType = 'task') {
		if(saveToType === 'task') {
			this.cachedTaskData = body;
		}
		else {
			this.cachedTicketsData = body;
		}
	}

	generateSavePayload(module = 'task') {
		const _payload = this.prepareSavePayload(this.fields, this.formData);
		const body = {
			conditions: _payload,
			source_workspace_id: this.sourceWorkspace.get('id'),
			target_workspace_id: this.targetWorkspace.get('id'),
			module,
		}
		return body;
	}

	@task(function* () {
		const body = this.generateSavePayload(this.moveItemType);
		// api requires filters to be passed like in queryhash of validate API
		const _payload = this.prepareFilterPayload(this.fields, this.formData, this.sourceWorkspace.get('id'));
		body.filter = _payload || [];

		this.cacheTemporaryData(body, this.moveItemType);

		let result;
		try {
			result = yield this.fetch.request(this.intl.formatMessage(API_URLS.FILTER_CONDITION, {
				module: this.moveItemType
			}), {
				method: 'POST',
				body
			});
		}
		catch(e) {
			result = { errors: e.errors };
			this.handleValidationErrors(e, {
				disableResetOnSave: true
			});
		}

		return yield result;
	}).drop()
	doSaveConditions;

	handleValidationErrors(e, options = {}) {
		let message = this.intl.t('fs.errors.something_went_wrong');
		if([VALIDATION_ERROR_CODES.WORKSPACE_DATA_MIGRATION_IN_PROGRESS, VALIDATION_ERROR_CODES.WORKSPACE_DATA_MIGRATION_BLOCKED].includes(e.code)) {
			message = e.message;
		}
		else {
			let shouldReset = false;
			if(this.extractTargetWSValidationErrors(e.errors)) {
				message = this.extractTargetWSValidationErrors(e.errors)?.message;
				shouldReset = true;
			} else if (this.extractConditionsValidationErrors(e.errors)) {
				message = this.extractConditionsValidationErrors(e.errors)?.errorMsg;
				shouldReset = true && !options.disableResetOnSave;
			} else {
				const {errorMsg, fields_deleted, code} = this.extractBaseValidationErrors(e.errors);
				if(code === VALIDATION_ERROR_CODES.INVALID_VALUE && fields_deleted.length > 0) {
					message = errorMsg;
					shouldReset = true && !options.disableResetOnSave;
				}
			}

			if(shouldReset) {
				this.resetSetConditionsForm();
				this.selectTab(MOVE_TICKETS_TABS.SET_CONDITIONS);
			}
		}
		this.flashMessages.danger(message);
	}

	async fetchTaskCount(payload = {}) {
		let result;
		const searchParams = new URLSearchParams();
		searchParams.append('query_hash', jsonStringify(payload));
		searchParams.append('only', 'count');
		try {
			result = await this.fetch.request(`tasks?${searchParams.toString()}`, {
				method: 'GET'
			});
		}
		catch(e) {
			this.flashMessages.warning(this.intl.t('fs.errors.something_went_wrong'));
		}
		return {
			count: result?.count || 0
		}
	}

	async fetchTicketCount(payload = {}) {
		let result;
		try {
			result = await this.store.query('ticket', {
				only: 'count',
				query_hash: jsonStringify(payload),
				workspace_id: this.sourceWorkspace.get('id')
			})
		} catch (e) {
			this.flashMessages.warning(this.intl.t('fs.errors.something_went_wrong'));
		}
		return {
			count: result?.meta?.count || 0
		}
	}

	@task(function* () {
		const _payload = this.prepareFilterPayload(this.fields, this.formData, this.sourceWorkspace.get('id'));
		const { count = 0 } = yield (this.isMoveTask ? this.fetchTaskCount(_payload) : this.fetchTicketCount(_payload));

		this.filterResult = {
			filtered: count,
			filteredAt: new Date(),
		};

		yield this.filterResult;
	}).drop()
	doApplyFilters;

	@task(function* () {
		const _payload = this.prepareFilterPayload(this.fields, this.formData, this.sourceWorkspace.get('id'));

		const result = yield this.fetch.request(API_URLS.WORKSPACE_DATA_MIGRATION, {
			method: 'POST',
			body: {
				filter: _payload,
				source_workspace_id: +this.sourceWorkspace.get('id'),
				target_workspace_id: +this.targetWorkspace.get('id'),
				module: this.moveItemType,
				count: this.filterResult?.filtered,
				triggered_at: this.filterResult?.filteredAt,
			}
		}).catch((e) => {
			this.handleValidationErrors(e);
		});

		return result;
	}).drop()
	doProceed;

	processMigrationHistory(history){
		const result = {};
		result.id = history.id;
		result.type = history.module;
		result.target = this.store.peekRecord('workspace', history.target_workspace_id)?.name || `<span class="font-style-italic">${this.intl.t('fs.workspaces.migrate.deleted_workspace')}</span>`;
		if(history.created_by)
			result.createdBy = this.store.peekRecord('agent', history.created_by)?.fullName;
		result.created = history.created_at,
		result.formattedMovedCount = `${history.moved_count || 0} / ${history.total_count}`;
		result.filtersUsed = history.filters.map((filter) => {
			const operatorText = this.intl.t(getTranslationKeyForOperator(filter.operator));
			return `${filter.condition} ${operatorText} ${filter.value}`;
		});
		result.migrationStatus = history.status;
		result.migrationStatusMeta = SYNC_HISTORY_LABEL_MAPS[history.status];
		result.url = history.url;
		return result;
	}

	hasCurrentSelectedMapping() {
		const mappings = this.store.peekAll('migrate-agent-workspace-mapping');
		const currentMapping = mappings.toArray().find((mapping) => {
			return mapping.sourceWorkspace.get('id') == this.sourceWorkspace.id &&
					mapping.targetWorkspace.get('id') == this.targetWorkspace.id;
		});
		return !!currentMapping;
	}

	@task(function* () {
		const result = yield this.fetch.request(API_URLS.WORKSPACE_MIGRATION_HISTORY, {
			method: 'GET'
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
		this.agentsGroupsService.taskInstance.then(() => true);
		this.rows = result.data_migrations.map(
					(migration) => this.processMigrationHistory(migration));
	}).drop() fetchMigrationHistory;

	@task(function* () {
		const _payload = this.prepareFilterPayload(this.fields, this.formData, this.sourceWorkspace.get('id'));
		let result = {};

		result = yield this.fetch.request(API_URLS.DATA_MIGRATION_PRE_VALIDATION, {
			method: 'POST',
			body: {
				source_workspace_id: +this.sourceWorkspace.get('id'),
				target_workspace_id: +this.targetWorkspace.get('id'),
				module: 'ticket',
				filter: _payload,
				triggered_at: this.filterResult?.filteredAt,
			}
		}).catch((e) => {
			result = {
				errors: e.errors
			}
			this.handleValidationErrors(e);
		});

		return yield result;
	}).drop() preValidateFields;

	@task(function* () {
		let result = {};
		result = yield this.fetch.request(API_URLS.DATA_MIGRATION_STATUS, {
			method: 'GET'
		});

		if('status' in result) {
			// show SCHEDULED as IN_PROGRESS
			const isScheduled = MIGRATION_STATUS_CONSTANTS[result.status] === MIGRATION_STATUS_CONSTANTS[1];
			this.currentSyncStatus = {
				status: isScheduled ? MIGRATION_STATUS_CONSTANTS[2] : MIGRATION_STATUS_CONSTANTS[result.status],
				progress: Math.round(result.progress_percentage || 0),
				type: result?.module || 'ticket',
				targetWorkspace: result?.target_workspace || '',
				total: 100,
			}
		}
		const prevShowMigrationStatus = this.showMigrationStatus;
		this.showMigrationStatus = result.status !== 0;
		/* istanbul ignore next */
		if(!this.showMigrationStatus && prevShowMigrationStatus) {
			this.selectTab(MOVE_TICKETS_TABS.MOVED_TICKETS_HISTORY);
			this.currentTab = MOVE_TICKETS_TABS.MOVED_TICKETS_HISTORY;
		}
		if(this.showMigrationStatus) {
			this.proceedToSetConditions();
		}
		return result;
	}).drop() fetchMigrationStatus;

	constructor() {
		super(...arguments);
		// pre-fetching migration status
		this.fetchMigrationStatus.perform();
		this.fetchWorkspaces.perform();
	}

	setupStatusPoll() {
		if (this.pollInstance) this.simplePoll.stopPolling(this.pollInstance);
		/* istanbul ignore next */
		const curveFn = () => [MIGRATION_STATUS_CONSTANTS[2], MIGRATION_STATUS_CONSTANTS[1]].includes(this.currentSyncStatus?.status);
		this.pollInstance = this.simplePoll.startPolling(() => {
			this.fetchMigrationStatus.perform()
		}, null, generateFibonacciCurveFn(
			this.currentSyncStatus,
			'progress',
			curveFn,
			MIGRATION_STATUS_POLL_TIME
		));
	}

	willDestroy() {
		super.willDestroy();
		if (this.pollInstance) this.simplePoll.stopPolling(this.pollInstance);
	}

	get isProceedEnabled() {
		return this.filterResult !== null && !this.doApplyFilters.isRunning &&
				this.filterResult.filtered <= this.maxMigrateLimit &&
				this.filterResult.filtered > 0;
	}

	get proceedDisabledTooltip() {
		if(this.filterResult?.filtered > this.maxMigrateLimit) {
			return this.intl.t('fs.workspaces.migrate.max_mapping_limit_warning', {
				item_type: this.intl.t(this.moveItemTypeStringKey)
			});
		}
		if(this.filterResult?.filtered === 0) {
			return this.intl.t('fs.workspaces.migrate.no_items_found', {
				item_type: this.intl.t(this.moveItemTypeStringKey)
			});
		}
		return this.intl.t('fs.validation.atleast_one_condition');
	}

	get showMaxMigrateLimitWarning() {
		return !this.doApplyFilters.isRunning && this.filterResult?.filtered > this.maxMigrateLimit;
	}

	get isApplyEnabled() {
		return this.fields.length > 0 && !this.isRuleAddDisabled;
	}

	@action
	async updateMoveItem() {
		const newKey = arguments[2];
		this.moveItemObj = {
			item_type: newKey
		}
		if(this.targetWorkspace) {
			const savePayload = this.generateSavePayload(newKey === MOVE_TASKS ? 'ticket' : 'task');
			this.cacheTemporaryData(savePayload, newKey === MOVE_TASKS ? 'ticket' : 'task');
		}

		if(!this.isTaskSavedConditionsFetched && newKey === MOVE_TASKS) {
			await this.fetchSavedConditions.perform('task');
			this.isTaskSavedConditionsFetched = true;
		}
		else {
			const cachedData = newKey === MOVE_TASKS ? this.cachedTaskData : this.cachedTicketsData;
			this.targetWorkspace = null;
			this.isRuleAddDisabled = false;
			this.filterResult = null;
			this.formData = EmberObject.create();
			this.fields = [];
			this.setRemainingNameChoices();
			if(cachedData) {
				this.processSavedResult(cachedData);
			}
			// if there is local state, load it
			this.ruleConditionInitiallyOpened = false;
			this.isInitiallyOpen = false;
		}
	}

	@action
	closeMigrationTool() {
		if(this.currentAccount.hasTempFeature('organize_workspace') || this.currentAccount.hasTempFeature('ws_configs_migration')){
			this.router.transitionTo('admin.workspaces.migrate.index');
		}
		else{
			this.router.transitionTo('admin.workspaces.index');
		}
	}

	@action
	toggleIncidentNotEnabledWarning() {
		this.showIncidentNotEnabledWarning = !this.showIncidentNotEnabledWarning;
	}

	@action
	proceedToSetConditions() {
		this.currentTab = 1;
	}

	@action
	openAGMappingModal() {
		this.isAddMappingModalOpen = true;
	}

	@action
	closeAddMappingModal() {
		this.isAddMappingModalOpen = false;
	}

	@action
	async onClickApplyFilter() {
		if (this.isAnyFieldError()) {
			this.filterResult = null;
			return;
		}
		const result = await this.doSaveConditions.perform();
		this.processValidationFromSave(result?.errors);
		if(result?.errors?.length > 0) return;
		await this.doApplyFilters.perform();
	}

	extractConditionsValidationErrors(errors) {
		const conditionsError = errors?.find((error) => error.field === 'conditions');
		if(conditionsError?.message) {
			return {
				errorMsg: conditionsError.message,
				fields_deleted: [],
				code: ''
			}
		}
	}

	extractBaseValidationErrors(errors) {
		const baseError = errors.find((error) => error.field === 'base');
		const { code = '', message = '{}' } = baseError || {};
		const parsedMessage = JSON.parse(message);
		const { fields_deleted = [], error = '' } = parsedMessage;
		return {
			fields_deleted,
			errorMsg: error,
			code
		}
	}

	extractTargetWSValidationErrors(errors = []) {
		const baseError = errors.find((error) => error.field === 'target_workspace_id');
		if(!baseError) return false;
		const { code = '', message = '' } = baseError || {};
		return {
			code,
			message
		}
	}

	processValidationFromSave(result = []) {
		let errorMap = {};
		const { code, fields_deleted } = this.extractBaseValidationErrors(result);

		if(code === VALIDATION_ERROR_CODES.INVALID_VALUE) {
			errorMap = fields_deleted.reduce((acc, curr) => {
				return {
					...acc,
					[curr]: true
				}
			}, {});
		}

		const newFields = [...this.fields].map((field) => ({...field}));
		newFields.forEach((field) => {
			field.showConditionModifiedWarning = !!errorMap[field.fieldName];
		});
		this.isInitiallyOpen = false;
		this.fields = [...newFields];
	}

	shouldShowNotEnabledWarning() {
		const isTicketTypeFieldPresent = this.fields.some((field) => field.fieldName === FIELD_NAMES.TICKET_TYPE);
		if(isTicketTypeFieldPresent) {
			return this.fields.some((field, index) => {
				if(field.fieldName === FIELD_NAMES.TICKET_TYPE) {
					const fieldValue = this.formData[`field_${index}`];
					return Array.isArray(fieldValue) ? fieldValue.some((value) => value === INCIDENT) : fieldValue === INCIDENT;
				}
			})
		}
		// if nothing is selected, it means both are selected virtually
		return true;
	}

	@action
	async onClickMoveTasks() {
		this.closeMoveTaskModal();
		await this.doProceed.perform();
		await this.fetchMigrationStatus.perform();
		this.setupStatusPoll();
	}

	@action
	closeMoveTaskModal() {
		this.isMoveTaskModalOpen = false;
	}

	get showUnresolvedTicketWarning() {
		const RESOLVED_OPTION = '4';
		const CLOSED_OPTION = '5';
		const fieldIndex = this.fields.findIndex((field) => field.fieldName === FIELD_NAMES.STATUS);

		// if status field is not present, it means all statuses are selected
		if(fieldIndex === -1){
			return true;
		}

		const field = this.fields[fieldIndex];
		const fieldValue = this.formData[`field_${fieldIndex}`];

		if(field.conditionName === 'is_in') {
			const checkOnLength1 = fieldValue.length === 1 && (fieldValue.includes(RESOLVED_OPTION) || fieldValue.includes(CLOSED_OPTION));
			const checkOnLength2 = fieldValue.length === 2 && fieldValue.includes(RESOLVED_OPTION) && fieldValue.includes(CLOSED_OPTION);
			return !(checkOnLength1 || checkOnLength2);
		} else {
			return !(fieldValue == RESOLVED_OPTION || fieldValue == CLOSED_OPTION);
		}
	}

	/* If oncall feature enabled and if user selected ticket type other that Service Request in filter
	   then we'll show oncall warning message. */
	
	get showOncallTicketWarning() {
		let oncallConditionFields = [];
		if (this.currentAccount.hasFeature('oncall_scheduling')) {
			oncallConditionFields = FieldValueMapping.filter((fieldValue) => {
				const fieldIndex = this.fields.findIndex((field) => field.fieldName === fieldValue.name);
				if(fieldIndex !== -1){
					const field = this.fields[fieldIndex];
					const fieldData = this.formData[`field_${fieldIndex}`];
					if(field.conditionName === 'is') {
						return fieldValue.values.includes(fieldData);
					}
				}
			});
			return isEmpty(oncallConditionFields);
		}
		return false;
	}


	@action
	async onClickProceed() {
		if(!this.hasCurrentSelectedMapping()) {
			this.currentTab = 0;
			return;
		}
		if(this.isMoveTask) {
			this.isMoveTaskModalOpen = true;
			return;
		}
		const result = await this.preValidateFields.perform();

		const { ticket_fields = [], sr_fields = [], ticket_fields_diff = [],
			service_item_diff = [], incident_not_enabled = false } = result || {};
		// API will send missing fields (_fields) and changed fields (_fields_diff)
		const hasMissingOrChangedFields = ticket_fields.length + sr_fields.length + ticket_fields_diff.length + service_item_diff.length > 0;

		if(this.targetWorkspace?.isITWorkspace && incident_not_enabled && this.shouldShowNotEnabledWarning()) {
			this.showIncidentNotEnabledWarning = true;
		}
		else if(hasMissingOrChangedFields) {
			this.isFieldsMissingModalOpen = true;
			this.showIncidentNotEnabledWarning = false;
		} else {
			this.showIncidentNotEnabledWarning = false;
			this.isFieldsMissingModalOpen = false;
			this.openFinalMigrationConfirmModal();
		}
	}

	@action
	onClickProceedBtn(toggleCallback) {
		// check if mapping is missing
		if(!this.hasCurrentSelectedMapping()) {
			toggleCallback();
		} else {
			this.onClickProceed();
		}
	}

	@action
	async submitWithFinalConfirmation() {
		this.closeFinalMigrationConfirmModal();
		await this.doProceed.perform();
		await this.fetchMigrationStatus.perform();
		this.setupStatusPoll();
	}

	@action
	openFinalMigrationConfirmModal() {
		this.confirmMigrationModalOpen = true;
	}

	@action
	closeFinalMigrationConfirmModal() {
		this.confirmMigrationModalOpen = false;
	}

	@action
	submitWithFieldsMissing() {
		this.isFieldsMissingModalOpen = false;
		this.openFinalMigrationConfirmModal();
	}

	@action
	closeFieldsMissingModal() {
		this.isFieldsMissingModalOpen = false;
	}

	@action
	updateSelectChoice(index) {
		this.filterResult = null;
		set(this.fields[index], 'isIncompleteField', false);
		set(this.fields[index], 'showConditionModifiedWarning', false);
	}

	isAnyFieldError() {
		let isAnyError = false;
		this.fields.forEach((field, index) => {
			const fieldValue = this.formData[`field_${index}`];
			const isEmpty = Array.isArray(fieldValue) ? fieldValue.length === 0 : fieldValue == null;
			set(this.fields[index], 'isIncompleteField', isEmpty);
			const hasConditionModifiedWarning = field.showConditionModifiedWarning;
			isAnyError = hasConditionModifiedWarning || isAnyError || isEmpty;
		});
		return isAnyError;
	}

	isShowMajorIncidentOption() {
		return this.isMajorIncidentEnabled(+this.sourceWorkspace?.get('id')) &&
				this.isMajorIncidentEnabled(+this.targetWorkspace?.get('id'));
	}

	setRemainingNameChoices() {
		if(this.isMoveTask) {
			this.nameRemainingChoices = this.allTaskMeta;
		}
		else if (!this.isShowMajorIncidentOption()) {
			this.nameRemainingChoices = [...this.allTicketMeta].filter((choice) => choice.value !== FIELD_NAMES.MAJOR_INCIDENT_TYPE);
		}
		else {
			this.nameRemainingChoices = this.allTicketMeta;
		}
	}

	setRemainingConditionChoices(domType = 'dropdown', value = '') {
		let conditionField = (domType === 'dropdown' || domType === 'dropdown_blank') ? 'choicelist' : domType;
		let choices = [];
		choices = CONDITION_OPERATORS[conditionField].map((choice) => {
			let tKey = getTranslationKeyForOperator(choice.text);
			return {
				...choice,
				text: this.intl.t(tKey),
			}
		});
		if(value === 'taskable_type') {
			choices = choices.filter((choice) => choice.value !== 'is_in');
		}
		if(this.isMoveTask && value === 'status') {
			choices = choices.filter((choice) => choice.value !== 'is');
		}

		this.conditionRemainingChoices = choices;
	}

	resetSetConditionsForm() {
		this.targetWorkspace = null;
		this.isRuleAddDisabled = true;
		this.fields = [];
		this.filterResult = null;
		this.confirmMigrationModalOpen = false;
		this.isFieldsMissingModalOpen = false;
	}

	@action
	onClickBackToMigration() {
		this.showMigrationStatus = false;
		this.currentTab = 0;
		if (this.pollInstance) this.simplePoll.stopPolling(this.pollInstance);
		this.resetSetConditionsForm();
	}

	@action
	onBackButtonClickInFinalConfirmation() {
		this.closeFinalMigrationConfirmModal();
		this.isFieldsMissingModalOpen = true;
	}

	@action
	setTargetWorkspace(newWorkspace) {
		this.targetWorkspace = newWorkspace;
		this.isRuleAddDisabled = false;
		this.filterResult = null;
		this.formData = EmberObject.create();
		this.fields = [];
		this.setRemainingNameChoices();
	}

	@action
	onAddCondition() {
		this.isInitiallyOpen = true
		// used to add new row of conditions
		const isEmptyRowExist = this.fields.find(field => field.fieldName === '');
		this.filterResult = null;
		if (!isEmptyRowExist) {
			const newRowData = { fieldName: '', selectedFieldChoice: [] };
			this.fields = [...this.fields, newRowData];
			this.ruleNameInitiallyOpened = true;
			this.ruleConditionInitiallyOpened = true;
		}
	}

	@action
	onDeleteCondition(index) {
		this.filterResult = null;
		// deleting the field at index
		this.fields.splice(index, 1);

		// re-indexing the formData
		for (let i = index; i < this.fields.length; i++) {
			set(this.formData, `field_${i}`,
					this.formData[`field_${i + 1}`]);
		}
		// deleting the last formData
		delete this.formData[`field_${this.fields.length}`];

		this.formData = EmberObject.create({...this.formData});

		// suppress initial open behavior
		this.isInitiallyOpen = false
		// triggering a re-render
		this.fields = [...this.fields.map((f) => ({...f}))];
		this.setRemainingNameChoices();
	}

	isMajorIncidentEnabled(id) {
		return this.currentAccount.majorIncidentEnabledWorkspaces?.includes(id);
	}

	getFieldChoiceText(choice) {
		const choiceTextKey = this.itemFieldsLabelKey;
		const choiceText = choice?.text.startsWith('fs.') ? this.intl.t(choice.text) : choice.text;
		return `${this.intl.t(choiceTextKey)}.${choiceText}`;
	}

	@action
	onNameChoiceUpdate(index, selectedRoleId) {
		this.isInitiallyOpen = true;
		const meta = this.isMoveTask ? this.allTaskMeta : this.allTicketMeta;
		const choice = {...meta.find(
				(choice) => choice.value == selectedRoleId)};
		// if major incident is not enabled in source or target workspace, remove Major Incident from ticket type options
		if(selectedRoleId === FIELD_NAMES.TICKET_TYPE && !(this.isShowMajorIncidentOption())) {
			choice.options = [...choice.options].filter((option) => option.id !== MAJOR_INCIDENT);
		}
		const newChoice = {
			fieldName: choice.value,
			selectedFieldChoice: [
				{
					...choice,
					text: this.getFieldChoiceText(choice),
				}],
			conditionName: '',
			selectedConditionChoice: [],
		};
		const oldChoice = this.fields[index];
		if (oldChoice) {
			this.selectedFieldIds[oldChoice.fieldname] = false;
		}
		this.selectedFieldIds[newChoice.fieldName] = true;
		this.fields[index] = newChoice;
		this.fields = [...this.fields];
		this.setRemainingNameChoices();
		this.ruleNameInitiallyOpened = false;
		this.ruleConditionInitiallyOpened = true;
		set(this.formData, `field_${index}`, null);
		this.filterResult = null;
	}

	getDepField(operator, fieldDomType, fieldName, fieldType) {
		if (!(['is_empty', 'is_not_empty'].includes(operator))) {
			if (fieldDomType === 'text') {
				return 'text';
			}
			if(fieldDomType === 'checkbox') {
				return 'choicelist_single';
			}
			if (fieldDomType === 'dropdown' || fieldDomType === 'dropdown_blank') {
				// autocomplete is not present for now
				if (fieldType === 'custom_lookup' || fieldType ===
						'custom_multi_lookup' ||
						[...Object.keys(FIELD_NAME_TO_PATH_MAP)].includes(fieldName)) {
					return 'autocomplete';
				}
				if (['is', 'is_not'].includes(operator)) {
					return 'choicelist_single';
				}
				return 'choicelist';
			}
			if (fieldDomType === 'date') {
				return 'date';
			}
		}
	}

	// EmberTableWrapper requires this method
	@action
	shortcutsHandler() {}

	@action
	onConditionChoiceUpdate(index, selectedConditionId) {
		this.isInitiallyOpen = true;
		const operator = this.conditionRemainingChoices.find(
				condition => condition.value === selectedConditionId,
		);
		const fieldData = this.fields[index];
		const selectedFieldChoice = fieldData.selectedFieldChoice;
		const newChoice = {
			...fieldData,
			fieldName: fieldData.fieldName,
			selectedFieldChoice,
			conditionName: operator.value,
			selectedConditionChoice: [operator],
			conditionalField: this.getDepField(operator.value,
					selectedFieldChoice[0].domType, fieldData.fieldName,
					selectedFieldChoice[0].fieldType),
		};
		if(newChoice.conditionalField === 'autocomplete') {
			if(selectedFieldChoice[0].fieldType === 'custom_lookup' ||
			selectedFieldChoice[0].fieldType === 'custom_multi_lookup')	{
				const { link, data_source_id } = selectedFieldChoice?.[0].lookup_config;
				// api expects datasource
				newChoice.datasource = data_source_id;
				newChoice.url = this.fetch.host.slice(
						0,
						this.fetch.host.length - 7,
				) + link;
			} else {
				// tags api is workspace specific
				newChoice.url = getAutocompleteSearchUrl({
					workspaceId: FIELDS_DEPENDING_ON_WORKSPACE.includes(newChoice.fieldName) ? this.sourceWorkspace.get('id') : null,
					module: 'ticket',
					path: FIELD_NAME_TO_PATH_MAP[newChoice.fieldName],
					setHost: true,
				});
				if(newChoice.fieldName === FIELD_NAMES.GROUP_ID) {
					newChoice.url += `&workspace_id=${this.sourceWorkspace.get('id')}`;
				}
			}
		}
		this.fields[index] = newChoice;
		this.fields = [...this.fields];

		set(this.formData, `field_${index}`, null);
		this.filterResult = null;
		this.ruleNameInitiallyOpened = false;
	}

	@action
	onConditionDropDownOpen(selectedRoleName) {
		const { domType, value} = selectedRoleName[0];
		this.setRemainingConditionChoices(domType, value);
	}

	@action
	updateFieldValue(index, o1, o2, value) {
		set(this.formData, `field_${index}`, value);
		set(this.fields[index], 'isIncompleteField', false);
		set(this.fields[index], 'showConditionModifiedWarning', false);
	}

	@action
	selectTab(index) {
		if(index == MOVE_TICKETS_TABS.SET_CONDITIONS) {
			this.setupStatusPoll();
			if (!this.showMigrationStatus) {
				if(!this.targetWorkspace) {
					this.fetchTicketMetaTask.perform().then(() => {
						this.fetchSavedConditions.perform(this.moveItemType);
					})
					.catch((e) => {
						if(!didCancel(e)) {
							throw e;
						}
					})
				} else {
					// refersh the filter count
					this.doApplyFilters.perform();
				}
			} else {
				this.resetSetConditionsForm();
			}
		}
		if(index == MOVE_TICKETS_TABS.MOVED_TICKETS_HISTORY) {
			this.fetchMigrationHistory.perform();
		}
	}

	@action
	dateUpdate() {}

	@action
	autoCompleteUpdateHandler(index, type, object, fieldName, value) {
		set(this.fields[index], 'isIncompleteField', false);
		set(this.formData, fieldName, value);
	}

	@action
	onFormSubmit(e) {
		e.preventDefault();
	}
}

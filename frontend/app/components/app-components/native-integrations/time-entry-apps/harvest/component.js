import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import BaseComponent from '../base/component';
import { task } from "ember-concurrency";
import { HARVEST_FORM_SCHEMA, OPTIONS, URL_END_POINTS } from 'freshservice/constants/mkp-integrations/time-entry-apps/harvest';
import translatePaths from 'freshservice/utils/translate-path-value';
import { TIMESHEET_APPS, INTEGRATABLE_TYPE } from 'freshservice/constants/mkp-integrations/time-entry-apps/common';
import TimeUtil from 'freshservice/utils/time-util';
const APP_NAME = 'harvest';
const DEFAULT_TIMER = '0.01';

/* Data structures
	client = [{id: 123, name: test}]
	project[clientId] = [{name: , id: },{name: , id: }]
	task[projectId] = [{id:, name:, },{id:, name:, }]
*/

export default class extends BaseComponent {
	@service fetch;
	@service store;
	@service('native-integration') integrationProxy;
	@service flashMessages;
	@service intl;
	@service v1Api;
	@service moment;

	@tracked harvestLoginModel = {};
	@tracked loginErrorModel = {}
	@tracked showLoginForm = false;
	@tracked clientList = [];
	@tracked projectList = {};
	@tracked taskList = {};
	@tracked harvestFormModel = {};
	@tracked harvestRemoteId = null;
	@tracked showHarvest = null;
	@tracked hasLoginError = false;
	@tracked harvestModel = this.store.createRecord('integrations/harvest');
	options = OPTIONS;

	constructor() {
		super(...arguments);
		this.showHarvestWidget();
		this.getIntegratedItem();
		if (this.harvestRemoteId) {
			this.showHarvest = false;
		}
		// Translating here as we're modifying the HARVEST_FORM_SCHEMA to hide/show tasks based on input args - fsTask
		this.formSchema = translatePaths(HARVEST_FORM_SCHEMA, this.intl);
		this.getDaily.perform();
		this.updateTaskField();
	}

	get moduleId() {
		return this.args?.moduleId;
	}
	get timeSheet() {
		return this.args.timeEntryModel;
	}

	get fsTask() {
		return this.args?.timeEntryModel?.task;
	}

	get model() {
		return this.args.model;
	}

	get isChecked() {
		return this.args.checked;
	}

	get isEnabled() {
		return this.args.enabled;
	}
	async validate() {
		if(this.showLoginForm) {
			this.flashMessages.danger(this.intl.t('fs.integrations.time_entry_apps.harvest.login_error'));
		} else {
			document.getElementsByClassName('harvest-submit')[0].click();
			return !this.harvestModel.validations.errors.length;
		}
	}
	@(task(function* () {
		yield this.harvestModel.validate();
	})) validateForm;

	@action
	async getIntegratedItem() {
		let resources = await this.integrationProxy.getIntegratedResourcesData(APP_NAME, this.moduleId, this.model.id, false);
		this.widgetData = resources.widget_data;
		this.applicationId = resources.widget_data?.app_info?.application?.id;
		this.integratedResource = resources.widget_data?.app_info?.integrated_resources;
		if (this.integratedResource && this.integratedResource.length) {
			let idx = this.integratedResource.findIndex(({ local_integratable_id }) => local_integratable_id === parseInt(this.timeSheet.id))
			this.harvestRemoteId = this.integratedResource[idx]?.remote_integratable_id;
		}
		if (this.isChecked) {
			this.registerSelf(APP_NAME, this);
		}
	}

	// Delete TimeEntry - Begins


	// Update Action -- Begins

	@action
	async saveOnUpdate(timeEntry) {
		const { checked = false } = this?.args ?? {};
		if (!checked) return;
		if (!this.harvestRemoteId) {
			await this.saveOnCreate(timeEntry);
		} else {
			// Call saveOnCreate.
			let timeValue = TimeUtil.getDecimalTimeFromTimeString(timeEntry?.timeSpent || timeEntry?.time_spent || 0);
			let bodyJson = {
				"hours": timeValue,
				"billable": timeEntry.billable,
				"notes": `${this.widgetData?.app_info?.configs?.harvest_note ?? ''} ${timeEntry?.note ?? ''}`,
				"spent_at": this.moment.moment(this.timeSheet.executedAt).format('YYYY/MM/DD'),
			};
			let payload = Object.assign({}, URL_END_POINTS.updateTimeEntry);
			payload.rest_url = this.intl.formatMessage(payload.rest_url, { remoteId: this.harvestRemoteId });
			payload["body"] = JSON.stringify(bodyJson);
			try {
				await this.makeProxyRequest(payload);
				return TIMESHEET_APPS.harvest.name;
			} catch (err) {
				throw TIMESHEET_APPS.harvest.name;
			}
		}
	}

	// Update Action -- Ends

	// Create Task -- Begins
	@action
	async createOrFetchTask(taskName) {
		let existingTask = await this.integrationProxy.fetchIntegratedResource(this.applicationId, this.fsTask.id.toString(), APP_NAME);
		if (existingTask["status"] === 'error') {
			await this.createTask(taskName);
		}
		else {
			this.harvestModel.task = existingTask?.integrated_resource?.remote_integratable_id;
		}
	}
	@action
	handleUpdate() {
		if (this.isChecked) {
			super.registerSelf(APP_NAME, this);
			if (this.hasLoginError) {
				this.flashMessages.danger(this.intl.t('fs.integrations.time_entry_apps.harvest.login_error'));
				this.showLoginForm = true;
			}
		}
		else {
			super.unRegisterSelf(APP_NAME);
		}
	}
	@action
	async createTask(taskName) {
		let task = {
			"name": taskName,
		};

		let bodyJson = {};
		bodyJson["task"] = task
		let payload = URL_END_POINTS.createTask;
		payload.rest_url = this.intl.formatMessage(payload.rest_url, { projectId: this.harvestModel.project });
		payload["body"] = JSON.stringify(bodyJson);
		try {
			let response = await this.makeProxyRequest(payload);
			if (response.status >= 400) {
				return;
			}
			await this.fetchHarvestTasks(taskName);
		} catch (err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	// fetchHarvestTasks and retrieveAndProcessTasks can be avoided if the backend
	// can return the header information of the response. The location in the header contains
	// the id of the newly created task. When the backend controller is written for this, we can
	// make these changes. @karthick.babu. This comment can be deleted after review
	async fetchHarvestTasks(taskName) {
		let payload = URL_END_POINTS.fetchTask;
		try {
			let proxyResponse = await this.makeProxyRequest(payload);
			if (proxyResponse == undefined || proxyResponse.text == undefined) {
				return;
			}
			let responseJson = JSON.parse(proxyResponse.text);
			await this.retrieveAndProcessTasks(responseJson, taskName);
		} catch (err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	async retrieveAndProcessTasks(jsonTasks, taskName) {
		for (let i = 0; i < jsonTasks.length; i++) {
			if (jsonTasks[i].task == undefined || jsonTasks[i].task.name != taskName) {
				continue;
			}
			let taskId = jsonTasks[i].task.id;
			this.harvestModel.task = taskId;
			this.taskList[this.harvestModel.project].push({ id: taskId, name: taskName });
			await this.addHarvestTaskToDb(taskId);
			return;
		}
	}

	async addHarvestTaskToDb(taskId) {
		await this.createIntegratedResource(taskId, this.fsTask.id);
	}

	// Create Task -- Ends

	async makeProxyRequest(payload) {
		let res = null;
		try {
			res = await this.integrationProxy.proxyRequest(this.options, payload);
			if (res.status > 400) {
				if (res.status !== 401) {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
					this.hasLoginError = false;
				}
				else if (res.status === 401) {
					this.hasLoginError = true;
				}
			}
			return res;
		} catch (err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	isError(error) {
		if (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			return true;
		}
		return false;
	}

	@action
	resetFields() {
		for (let i = 0; i < this.formSchema.fields.length; i++) {
			set(this.harvestFormModel, `${this.formSchema.fields[i].name}`, null);
			set(this.formSchema.fields[i], 'getChoices', []);
		}
		this.projectList = {};
		this.taskList = {};
		this.clientList = [];
	}
	// Beginning of Harvest Form Rendering
	@(task(function* (hasLoginClicked = false) {
		let payload = URL_END_POINTS.clientField;
		this.resetFields();
		let proxyResponse = yield this.makeProxyRequest(payload);
		if (this.hasLoginError) {

			if (hasLoginClicked) {
				this.flashMessages.danger(this.intl.t('fs.integrations.time_entry_apps.harvest.login_error'));
				this.toggleForm(true);

				return;
			}
			return;
		}
		else if (!proxyResponse) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
		yield this.parseDailyData(JSON.parse(proxyResponse.text));
	}).drop()) getDaily;

	async parseDailyData(jsonResponse) {
		let projects = jsonResponse?.projects;
		let clientIds = new Set();
		if (this.isError(projects == undefined)) {
			return;
		}
		for (var i = 0; i < projects.length; i++) {
			let project = projects[i];
			let clientId = project.client_id;
			if (!clientIds.has(clientId)) {
				this.clientList.push({ id: clientId.toString(), name: project.client });
				clientIds.add(clientId);
			}
			if (this.projectList[clientId] === undefined) {
				this.projectList[clientId] = [];
			}
			this.projectList[clientId].push({ id: project.id.toString(), name: project.name }); //There can't be multiple projects with same project id and client id.
			if (this.taskList[project.id] === undefined) {
				this.taskList[project.id] = [];
			}
			if (project.tasks.length > 0) {
				this.taskList[project.id].push(...this.transformTasks(project.tasks));
			}
		}
		if (this.clientList.length == 0) {
			return;
		}
		await this.updateClientField(this.clientList[0]);
	}
	transformTasks(taskArr) {
		return taskArr.map(task => { task.id = task.id.toString(); return task }
		);
	}


	async updateClientField(client) {
		this.harvestModel.client = client.id;
		set(this.formSchema.fields[0], 'getChoices', this.clientList);
		await this.updateProjectField(client.id);
	}

	async updateProjectField(clientId) {
		let project = this.projectList[clientId];
		if (project === undefined || project.length <= 0) {
			return;
		}
		this.harvestModel.project = project[0].id;
		set(this.formSchema.fields[1], 'getChoices', project)
		await this.updateTaskField(project[0].id);
	}

	async updateTaskField(projectId = undefined) {
		if (projectId) {
			let task = this.taskList[projectId];
			if (task === undefined || task.length <= 0) {
				return;
			}
			this.harvestModel.task = task[0].id;
			set(this.formSchema.fields[2], 'getChoices', task)
		}

		this.showTaskField();
	}

	@action
	showTaskField() {
		if (this.fsTask != undefined) {
			set(this.formSchema.fields[2], 'hidden', true);
		} else {
			set(this.formSchema.fields[2], 'hidden', false);
		}
	}

	// End of Harvest Form Rendering

	showHarvestWidget() {
		this.showHarvest = this.integrationProxy.isAppInstalled(APP_NAME);
	}

	// @action
	// toggleSelectAppDetails(){
	// 	this.harvestLabelChecked = !this.harvestLabelChecked;
	// }

	@action
	toggleForm(show = null) {
		this.showLoginForm = show !== null && show.constructor === Boolean ? show : !this.showLoginForm;
	}

	@action
	updateLoginState(currentState) {
		this.isLoggedIn = currentState;
		this.hasLoginError = false;
	}
	//Validate - Begin
	@action
	async handleValidate() {
		// When the login form is displayed return validation as false.
		if (this.showLoginForm)
			return false;
		let { validations } = await this.harvestModel.validate();
		return validations.isValid;
	}

	// Validate - Ends

	// Save Action - Begins
	@action
	async saveOnCreate(timeEntry) {
		if (this.fsTask != undefined) {
			await this.createOrFetchTask(this.fsTask.title);
		}
		this.handleValidate();

		let bodyJson = {
			"project_id": this.harvestModel.project,
			"task_id": this.harvestModel.task,
			"hours": this.timeSheet.timeSpent || DEFAULT_TIMER,
			"notes": `${this.widgetData?.app_info?.configs?.harvest_note ?? ''} ${this.timeSheet?.note ?? ''}`,
			"spent_at": this.moment.moment(this.timeSheet.executedAt).format('YYYY/MM/DD'),
			"billable": timeEntry.billable
		};
		let payload = URL_END_POINTS.addEntry;
		payload["body"] = JSON.stringify(bodyJson);
		let proxyResponse = await this.makeProxyRequest(payload);
		if (proxyResponse == undefined) {
			return;
		}
		let jsonResponse = JSON.parse(proxyResponse.text)
		this.harvestRemoteId = jsonResponse.id;
		if (this.harvestRemoteId == undefined) {
			throw TIMESHEET_APPS.harvest.name;
		}
		else {
			this.createIntegratedResource(this.harvestRemoteId, timeEntry?.id);
			return TIMESHEET_APPS.harvest.name;
		}
	}

	@action
	updateCallback(model, property, value) {
		set(model, property, value);
		if (property === 'client') {
			this.updateProjectField(value);
		}
		else if (property == 'project') {
			this.updateTaskField(value);
		}
	}

	async createIntegratedResource(remoteId, localId, integratableType = INTEGRATABLE_TYPE) {
		await this.integrationProxy.createIntegratedResource(this.applicationId, remoteId, localId, integratableType);
		await this.integrationProxy.getIntegratedResourcesData(APP_NAME, this.moduleId, this.model.id)
	}
	// Save Action - Ends
}
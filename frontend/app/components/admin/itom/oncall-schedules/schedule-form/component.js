import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import { CREATE_SCHEDULE_FORM } from 'freshservice/constants/admin/itom/oncall-schedules';

export default class AdminItomOncallSchedulesCreateScheduleComponent extends Component {

	formSchema = null;
	hintConfig = {
		agentGroupId: 'ui-components/form-fields/field-hint'
	};

	@service intl;
	@service agentsGroups;
	@service currentAccount;
	@service store;
	@service flashMessages;
	
	@tracked disableSave = false;
	
	@reads('args.schedule') scheduleModel;

	/**
	 * Validate and save schedule
	 */
	@(task(function* () {
		this.disableSave = true;
		let { validations } = yield this.scheduleModel.validate();	
		if (validations.isValid && this.scheduleModel.hasDirtyAttributes) {
			const workspaceName = this.currentAccount.getWorkspaceNameById(this.currentAccount.currentWorkspaceId);
			this.scheduleModel.name = this.scheduleModel.name?.trim();
			this.scheduleModel.description = this.scheduleModel.description?.trim();
			this.scheduleModel
				.save({
					adapterOptions: {
						workspace_name: workspaceName,
						mode: this.scheduleModel.isNew ? 'new' : 'edit'
					}
				})
				.then(() => {
					const successText = this.intl.t('fs.oncall_schedule.schedule.success');
					this.flashMessages.success(successText);
					this.args.onSaveSuccess(this.scheduleModel);
				})
				.catch(error => {
					this.disableSave = false;
					const duplicateNameError = error.errors?.[0].detail?.code === 'ocs_duplicate_schedule';
					if (duplicateNameError) {
						this.flashMessages.danger(this.intl.t('fs.oncall_schedule.schedule.name_already_taken'));
					} else {
						this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
					}
				});
		} else{
			this.disableSave = false;
		}
	}).drop()) saveSchedule;

	@(task(function* () {
		yield this.agentsGroups.taskInstance;
		this.loadAgentGroupChoices();
	}).drop()) initTask;

	constructor() {
		super(...arguments);
		this.formSchema =  CREATE_SCHEDULE_FORM(this.intl);
		if(!this.scheduleModel.isNew) {
			const agentGroupField = this.formSchema.fields.find(field => field.name === 'agentGroupId');
			set(agentGroupField, 'editable', false);
			set(agentGroupField, 'hint', {
				asTooltip: true,
				helpText: this.intl.t('fs.oncall_schedule.schedule.agent_group_disabled_tooltip'),
				tooltipClasses: 'info-tooltip-container',
				tooltipPosition: 'bottom',
			});
		}
		this.initTask.perform();
	}

	/**
	 * Load the agent groups list in the dropdown form
	 */
	loadAgentGroupChoices() {
		let choices = this.agentsGroups.getGroupObjectsByWorkspace(this.currentAccount.currentWorkspaceId);
		const activeGrps = [];
		choices = choices.reduce((acc, val) => {
			const obj = { id: val.id, value: val.name, disabled: !!val.ocsScheduleId, isTooltip: !!val.ocsScheduleId, tooltipInfo: 'fs.oncall_schedule.schedule.agent_group_tooltip'};
			if (val.ocsScheduleId) {
				acc.push(obj); 
			} else {
				// Push non-disabled value to different array
				activeGrps.push(obj); 
			}
			return acc;
		}, []);
		
		choices = [...activeGrps, ...choices];
		
		const agentGroupField = this.formSchema.fields.find(field => field.name === 'agentGroupId');
		set(agentGroupField, 'getChoices', choices);
	}

	/**
	 * 
	 * @param {*} model 
	 * @param {*} fieldName 
	 * @param {*} value 
	 * @param {*} field 
	 * @returns 
	 * On changing of agent group dropdown value, it will check if the option is disabled or not
	 * and assign to the model
	 */
	@action
	onUpdate(model, fieldName, value, field) {
		const prevValue = model[fieldName];
		if (fieldName === 'agentGroupId' && prevValue !== value) {
			const selectedOption = field.options.find(({ id }) => id == value);
			if (!selectedOption || selectedOption.disabled) {
				return false;
			}
			set(model, 'agentGroupId', +value);
			set(model, 'agentGroupName', selectedOption.value);
		}
		set(model, fieldName, value);
	}

	/**
	 * Rollback unsaved attributes of schedule model and close the modal
	 */
	@action
	onCancel() {
		this.scheduleModel.rollbackAttributes();
		this.args.onCancel();
	}
}
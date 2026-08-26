import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { isPresent } from '@ember/utils';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { next } from '@ember/runloop';

import { TRIGGER_TYPES, CHANNEL_INFO, NO_TRIGGER_CONFIGURED_EMPTY_STATE_SVG, getPlanBasedTriggerTypeChoices } from 'freshservice/constants/triggers/form';
export default class ModuleTriggersListComponent extends Component {
	@service intl;
	@service store;
	@service moment;
	@service workspaces;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service dateTimeFormats;

	@tracked isDeleteModalOpen = false;
	@tracked triggerToBeDeleted; 
	@tracked selectedTriggerToEdit;
	@tracked isTriggerEditFormModalOpen = false;

	triggerTypes = TRIGGER_TYPES;
	channelInfo = CHANNEL_INFO;
	hasAbleToViewTriggerPermission = this.currentUser.hasAbility('view_triggers', this.workspaceId);
	hasAbleToEditTriggerPermission = this.currentUser.hasAbility('edit_triggers', this.workspaceId);
	hasAbleToCreateTriggerPermission = this.currentUser.hasAbility('create_triggers', this.workspaceId);
	hasAbleToDeleteTriggerPermission = this.currentUser.hasAbility('delete_triggers', this.workspaceId);
	triggerTypeChoices = getPlanBasedTriggerTypeChoices(this.currentAccount.subscription.subscription_plan, this.hasAbleToEditTriggerPermission);

    get isModernPage() {
        return window.mode === 'modern-ui';
    }

	get workspaceId() {
		return this.args.workspaceId;
	}

	get isCurrentWorkspace() {
		return this.currentAccount.currentWorkspaceId === this.workspaceId;
	}

	get ableToCreateTrigger() {
		return this.hasAbleToCreateTriggerPermission && this.isCurrentWorkspace;
	}

	get showCreateEmptyStateBtn() {
		return this.args.showCreateEmptyStateBtn && this.ableToCreateTrigger;
	}

	get emptyStateHintText() {
		return this.args.emptyStateHintText || '';
	}

	get emptyStateMessage() {
		return this.args.emptyStateMessage || this.intl.t('fs.surveys.empty_state_text');
	}

	get emptyStateImgUrl() {
		return this.args.emptyStateImgUrl || NO_TRIGGER_CONFIGURED_EMPTY_STATE_SVG;
	}

	@action
	ableToViewTrigger(trigger) {
		let hasViewAccess = this.args.associateTriggerView
			? this.currentUser.hasAbility('view_triggers', trigger.workspaceId)
			: this.hasAbleToViewTriggerPermission
		return hasViewAccess;
	}

	@action
	ableToEditTrigger(trigger) {
		let hasEditAccess = this.args.associateTriggerView
			? this.currentUser.hasAbility('edit_triggers', trigger.workspaceId)
			: (this.hasAbleToEditTriggerPermission && this.isCurrentWorkspace)
		return hasEditAccess;
	}

	@action
	ableToDeleteTrigger(trigger) {
		let hasDeleteAccess = this.args.associateTriggerView
			? this.currentUser.hasAbility('delete_triggers', trigger.workspaceId)
			: (this.hasAbleToDeleteTriggerPermission && this.isCurrentWorkspace)
		return hasDeleteAccess;
	}


	@action
	ableToActivateTrigger(trigger) {
		const triggerTypeSupported = this.triggerTypeChoices && this.triggerTypeChoices.find(choice => choice.value === trigger.triggerType);
		return isPresent(triggerTypeSupported);
	}

	@action
	isSurveyFromCurrentWorkspace(wsId) {
		return this.currentAccount.currentWorkspaceId.toString() === wsId;
	}

	@action
	associatedSurveyUrl(surveyId, wsId) {
		return `/ws/${wsId}/a/admin/surveys/${surveyId}/edit`
	}

	@action
	triggerCreatedAtDate(triggerCreatedAt) {
		const dateFormat = this.dateTimeFormats.getFormat["dateWithoutDayFormatted"];
		return this.moment.moment(triggerCreatedAt).format(dateFormat);
	}

	@action
	openDeleteConfirmationPopup(trigger) {
		this.isDeleteModalOpen = true;
		this.triggerToBeDeleted = trigger;
	}

	@action
	closeAction() {
		this.isDeleteModalOpen = false;
		this.triggerToBeDeleted = null;
	}

	@(task(function* (trigger, value) {
		trigger.active = value;

		yield trigger.quickAssign({ active: trigger.active }, {
			adapterOptions: { workspaceId: trigger.workspaceId }
		}).then((trigger) => {
			this.store.pushPayload(trigger);
		}).catch((e) => {
			if(e?.errors?.[0]?.detail?.code=== 'active_channel_not_present') {
				this.flashMessages.danger(this.intl.t('fs.surveys.errors.active_channel_not_present'));
			} else {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
			trigger.rollbackAttributes();
		});

	}).restartable()) toggleTriggerActiveStatus;

	@(task(function* () {
		yield this.triggerToBeDeleted.destroyRecord({
			adapterOptions: { workspaceId: this.triggerToBeDeleted.workspaceId }
		}).then(() => {
			this.flashMessages.success(this.intl.t('fs.surveys.delete_success_msg', { trigger_name: this.triggerToBeDeleted.name }), { htmlSafe: true });
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

		this.isDeleteModalOpen = false;
		this.args.refreshListView?.();
	}).drop()) deleteTriggerTask;

	@action
	openTriggerEditModal(trigger) {
		this.isTriggerEditFormModalOpen = true;
		this.fetchTriggerTask.perform(trigger);
	}

	@(task(function* (trigger) {
		try {
			this.selectedTriggerToEdit = yield this.store.findRecord('survey-trigger', trigger.id, { adapterOptions: { workspaceId: trigger.workspaceId } });
		} catch {
			this.flashMessages.clearMessages();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchTriggerTask;

	@action
	handleOnTriggerModalClose() {
		next(() => {
			if (this.selectedTriggerToEdit.hasDirtyAttributes) {
				this.selectedTriggerToEdit.rollbackAttributes();
				
				// The rollbackAttributes() method doesn't revert relationship changes, so we need to manually restore the survey to its previous state				
				if (this.selectedTriggerToEdit.surveyId) {
					const oldSurveyRecord = this.store.peekRecord('survey', this.selectedTriggerToEdit.surveyId);
					oldSurveyRecord && (this.selectedTriggerToEdit.survey = oldSurveyRecord);
				}
			}
			this.isTriggerEditFormModalOpen = false;
		});
	}
}

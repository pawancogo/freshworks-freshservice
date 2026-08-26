import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import translatePaths from 'freshservice/utils/translate-path-value';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { BASICS_FORM_SCHEMA, getAllTriggerTypeChoices, getPlanBasedTriggerTypeChoices } from 'freshservice/constants/triggers/form';
import { ALL_OR_ANY_OPTIONS } from 'freshservice/constants/advanced-view-query-form';

export default class ModuleTriggerFormBasicsComponent extends Component {
	@service intl;
	@service store;
	@service currentAccount;
	@service currentUser;
	@service workspaces;
	@service flashMessages;
	@service ('survey-serv') surveyServService;

	
	@tracked showBasicsForm = true;
	@tracked showAssociateSurveyForm = false;
	@tracked showError = false;
	@tracked triggerTypeChoices;
	editTriggerPage = this.args.editTriggerPage;
	allOrAnyOptions = ALL_OR_ANY_OPTIONS;

	get model() {
		return this.args.model;
	}

	get validations() {
		return this.model.validations;
	}

	get modalTitle() {
		return this.editTriggerPage ? this.intl.t('fs.surveys.edit_trigger') : this.intl.t('fs.surveys.create_trigger');
	}

	get hideRemoveSurveyBtn() {
		return this.args.disableRemoveBtn || !this.args.triggerEditable;
	}

	get subscribedPlan() {
		return this.currentAccount.subscription.subscription_plan;
	}

	get formSchema() {
		let schema = BASICS_FORM_SCHEMA(this.onBasicFormUpdate, this.args.triggerEditable, this.triggerTypeChoices);
		translatePaths(schema, this.intl);

		return schema;
	}

	constructor() {
		super(...arguments);

		this.triggerTypeChoices = getPlanBasedTriggerTypeChoices(this.subscribedPlan, this.args.hasAbleToEditTrigger);
		this.validatePlanBasedFeatures();

		if (this.model.surveyId) {
			this.fetchSurveyRecordTask.perform(this.model.surveyId);
		}
	}

	@(task(function* (surveyId) {
		yield this.store.findRecord('survey', surveyId, { reload: true, adapterOptions: { workspaceId: this.model.survey?.workspaceId } }).then((survey) => {
			this.model.survey = survey;
		}).catch((error) => {
			let msg = this.intl.t('fs.errors.something_went_wrong');
			if (+error?.errors?.[0].status === HTTP_STATUS_CODES.BadRequest) {
				msg = this.intl.t('fs.surveys.errors.associated_survey_deleted');
			}
			this.flashMessages.danger(msg);
		});

	}).drop()) fetchSurveyRecordTask;

	@action
	onBasicFormUpdate(model, property, value) {
		if (property === 'triggerType' && this.model.triggerType !== value) {
			if (this.editTriggerPage) {
				this.resetConfigChanges();
			} else {
				Object.keys(this.model.changedAttributes()).length > 0 && this.resetConfigChanges();
			}
		}
		set(model, property, value);
	}

	resetConfigChanges() {
		this.model.event = undefined;
		this.model.conditionData = {};
		this.model.audience = undefined;
		this.model.schedule = undefined;
		this.model.reminderDays = [];
		this.model.regulate = {};
		this.model.surveyLinkExpiryInDays = undefined;
		
		const matchCondition = this.allOrAnyOptions.find(entry => entry.id === 'any');
		this.model.channels = [];
		// In certain scenarios, the standard assignment operator may not trigger Ember's reactivity system. Therefore, we utilize Ember.set() to ensure proper change detection
		set(this.model, 'matchConditionType', matchCondition);
		this.validatePlanBasedFeatures();
	}


	validatePlanBasedFeatures() {
		if (this.editTriggerPage) {
			let isChoicePresent = this.triggerTypeChoices.find(choice => choice.value === this.model.triggerType);

			this.args.updateTriggerModalState?.(!isChoicePresent);
			//Choice won't be present in downgrade scenario
			if (!isChoicePresent) {
				this.triggerTypeChoices = getAllTriggerTypeChoices(this.subscribedPlan, this.args.hasAbleToEditTrigger);
			}
		}
	}

	@action
	onNextPage() {
		if (this.validations.attrs.name.isValid && this.validations.attrs.description.isValid && this.validations.attrs.surveyId.isValid) {
			this.args.goToNextTab();
			this.showError = false;
		} else {
			this.showError = true;
		}
	}

	@action
	onDissociateSurvey() {
		this.model.surveyId = null;
		this.model.channels = null;
	}

	@action
	toggleAssociateSurveyModal() {
		this.showAssociateSurveyForm = !this.showAssociateSurveyForm;
		this.showBasicsForm = !this.showBasicsForm;

		this.surveyServService.toggleNewTriggerModalClassName(this.showAssociateSurveyForm, 'associate-survey-mode');
		this.surveyServService.toggleNewTriggerModalClassName(false, 'preview-mode');
	}
}

import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { isPresent } from '@ember/utils';
import { notifyPropertyChange } from '@ember/object';
import { assert } from '@ember/debug';
import EmberObject from '@ember/object';
import { FEEDBACK_FORM_DEFAULT_FIELDS, FEEDBACK_URL } from 'freshservice/constants/app-components/feedback-form';

import translatePaths from 'freshservice/utils/translate-path-value';
export default class FeedbackModalForm extends Component {

   // TODO: Implement a common method to retrieve the feedback message in this component.
   @reads('args.getFeedbackFormPayload') getFeedbackFormPayload;
   @reads('args.fields') fields;

   @service fetch;
   @service flashMessages;
   @service intl;

   formSchema;
	 @tracked modelSchema = this.createTrackedObject(EmberObject.create({}));

  /**
   * Creates a tracked object that triggers reactivity on modifications to any field.
   * 
   * @param {Object} initialObject - The initial object to be tracked.
   * @returns {Proxy} - A proxy object that wraps the initial object.
   */
  createTrackedObject(initialObject) {
    return new Proxy(initialObject, {
      set: (target, property, value) => {
        target.set(property, value);
        notifyPropertyChange(this, 'modelSchema') // Reassign to trigger reactivity
        return true;
      }
    });
  }

	constructor() {
		super(...arguments);
		// Assertions for mandatory props
		const mandatoryProps = [
		  'toggleFeedbackModal',
		  'formTitle',
		  'fields',
		  'getFeedbackFormPayload'
		];
		
		mandatoryProps.forEach(prop => {
		  assert(`${prop} is required`, isPresent(this.args[prop]));
		});

	  let fields = this.mergeFields(this.fields, FEEDBACK_FORM_DEFAULT_FIELDS);
	  translatePaths(fields, this.intl);
		this.formSchema = {
			name: 'feedback-modal-form',
			fields,
		};
	}

	get isDisabled() {
		return !Object.entries(this.modelSchema).some(([key, value]) => {
			return key !== 'feedbackComments' && isPresent(value);
		});
	}

	/**
	* Merges model fields with default fields.
	* 
	* @param {Array} customFields - Custom fields
	* @param {Array} defaultFields - Default fields
	*/
	mergeFields(customFields, defaultFields) {
		const fieldsMap = customFields.reduce((map, field) => {
			map[field.name] = field;
			return map;
		}, {});
	
		// Add defaultFields to the map only if they don't exist in customFields
		defaultFields.forEach(field => {
			if (!fieldsMap[field.name]) {
				fieldsMap[field.name] = field;
			}
		});
	
		return Object.values(fieldsMap);
	}

  @task(function* () {
		let payload = this.getFeedbackFormPayload(this.modelSchema);
    const { feedbackSubject, feedbackMailType, feedbackMsg } = payload || {};
		const options = {
				method: 'POST',
				body: {
					feedback_msg: feedbackMsg,
					feedback_subject: feedbackSubject,
					feedback_mail_type: feedbackMailType
				}
		};
		const url = FEEDBACK_URL, isPublicUrl = true;

		try {
			yield this.fetch.request(url, options, isPublicUrl);
			this.args.toggleFeedbackModal();
			this.args.onSuccess();
		}
		catch {
			const errorMsg = this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(errorMsg);
		}
	}).drop()
	submitFeedback;

	@action
	onCancelModal() {
		this.args.toggleFeedbackModal();
		this.args.onCancel();
	}
}
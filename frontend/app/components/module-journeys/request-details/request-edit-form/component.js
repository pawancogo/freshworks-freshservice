import Component from '@glimmer/component';
import EmberObject, { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { validator, buildValidations } from 'ember-cp-validations';
import { getOwner } from '@ember/application';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';

export default class RequestEditFormComponent extends Component {
  @service fetch;
  @service flashMessages;
  @service intl;
  @service exceptionHandler;
  @service store;

  @tracked editRequestSchema;
  @tracked reassignmentConfirmation = false;
  @tracked isRequestForRequired;
  @tracked journeyRequest;
  @tracked reassignmentConfirmationMessage;

  constructor() {
    super(...arguments);
    this.initializePage();
  }

  initializePage() {
    this.journeyRequest = this.args.journeyRequest;
    this.editRequestSchema = null;
    this.isRequestForRequired = !!this.args.meta?.is_request_for_required;

    // Validations for the title field
    const rules = {
      title: [
        validator('presence', true),
        validator('length', {
          min: 1,
          max: 255
        })
      ]
    };

    if (this.isRequestForRequired) {
      rules.requestedFor = [
        validator('presence', true)
      ];
    }

    const validations = buildValidations(rules);
		// eslint-disable-next-line
    this.editRequestSchema = EmberObject.extend({
      title: this.journeyRequest.title
    })
			.reopen(validations)
			.create(getOwner(this).ownerInjection());
    
    const requestedFor = this.journeyRequest?.requestedFor ? {
      id: this.journeyRequest.requestedFor.id,
      name: this.journeyRequest.requestedFor.name,
      value: `${this.journeyRequest.requestedFor.name} <${this.journeyRequest.requestedFor.email}>`
    } : null;
    set(this.editRequestSchema, 'requestedFor', requestedFor);
  }

  /**
   * This method is to get the requester search url
   * NOTE: request_for is the field name for the request for in the journey request form
   * 
   * @returns {String} The requested for search url
   */
  get requesterSearchUrl() {
    return `/lookup_choices?field_name=request_for&form_id=${this.journeyRequest?.formId}&module=journey`;
  }

  /**
   * Callback method from the from the form component
   * to update the model
   * @param {Object} model 
   * @param {String} property 
   * @param {String} value 
   */
  @action
  onUpdate(model, property, value) {
    set(model, property, value);
  }

  /**
   * This method is to confirm the reassignment of the request for
   * If the reassignment is confirmed, shows the reassignment confirmation modal
   * If the reassignment is not confirmed, updates the request title and request for
   */
  @action
  async confirmAndUpdateJourneyRequest() {
    const { validations } = await this.editRequestSchema.validate();
    if (!validations.isValid) {
      return;
    }
    
    const prevRequestedFor = this.journeyRequest?.requestedFor;
    const newRequestedFor = this.editRequestSchema?.requestedFor;
    this.reassignmentConfirmation = prevRequestedFor?.id !== newRequestedFor?.id;

    if (this.reassignmentConfirmation) {
      const rootkey = 'fs.journeys.journey_requests.edit_request';
      this.reassignmentConfirmationMessage = this.intl.t(`${rootkey}.line1`, {
        newRequestedFor: newRequestedFor?.value || this.intl.t(`${rootkey}.unassigned`)
      }) + this.intl.t(`${rootkey}.line2`); 
    } else {
      this.updateJourneyRequest.perform();
    }
  }

  @action
  hideReassignmentConfirmation() {
    this.reassignmentConfirmation = false;
    this.reassignmentConfirmationMessage = null;
  }

  /**
   * This method is to updated the request title and request for
   * On successful update, shows the success message and sets the new title and request for
   * On failure, shows the error message
   */
  @task(function* () {
    this.hideReassignmentConfirmation();
    const { validations } = yield this.editRequestSchema.validate();
    if (validations.isValid) {
      try {
        const requestedForId = this.editRequestSchema.requestedFor?.id;
        yield this.fetch.request(`journeys/requests/${this.journeyRequest.displayId}`, {
          method: 'PATCH',
          body: {
            title: this.editRequestSchema.title,
            requested_for_id: requestedForId
          }
        }, null, 'journey');
        // Update the requestedFor field with the user object
        if (requestedForId) {
          const user = yield this.store.findRecord('user', requestedForId);
          this.journeyRequest.requestedFor = user;
        }
        // Update the title of the journey request
        this.journeyRequest.title = this.editRequestSchema.title;
        this.flashMessages.success(this.intl.t('fs.journeys.journey_requests.request_updated'));
        this.args.toggleTitleEditModal();
       } catch(err) {
        this.exceptionHandler.handleException(err);
      }
    }
	}).drop() 
	updateJourneyRequest;
}

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import { task, all } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import moment from 'moment';
import { SUMMARY_FIELDS } from 'freshservice/constants/changes/common';

/**
 * ModuleChangesSummaryModal is responsible for showing the passed change modal
 * along with formfields in options.
 * Will fetch the impacted services and change planning fields if present
 * and show in the component.
 */
export default class ModuleChangesSummaryModal extends Component {
  @reads('args.options.formFields') formFields;
  @reads('args.model') model;

  @service intl;
  @service flashMessages;
  @service store;
  @service dateTimeFormats;
  @service agentsGroups;

  @tracked associatedServices;
  @tracked planningFields;

  get fields() {
    return SUMMARY_FIELDS.map(field => {
      return this.getField(field);
    })
  }

  get dateFormat() {
		return this.dateTimeFormats.getFormat['dateTimeAtWithoutDayFormattedAt'];
	}

  /**
   * Will fetch the planning fields and impacted services for change details
   */
  @(task(function *() {
    const getImpactedServicesPromise = this.model.fetchAssociatedImpactedServices?.()?.catch(() => {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    });
    const getPlanningFieldsPromise = this.store.query('change-planning-field', {
      adapterOptions: {
        moduleId: this.model.displayId
      }
    }).catch(() => {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    });

    this.args.setLoading?.(true);
    this.associatedServices = [];
    this.planningFields = [];
		const [impactedServices] = yield all([
      getImpactedServicesPromise,
      getPlanningFieldsPromise
    ]);

    this.associatedServices = impactedServices?.associated_impacted_services?.map((item) => {
      return item.service.name;
    });

    this.mapPlanningFields();
    this.args.setLoading?.(false);
	}).drop()) fetchChangeRelatedDetails;

  constructor() {
    super(...arguments);
    // Assert mandatory params
		assert(
			'change model is required',
			isPresent(this.model)
		);
    assert(
			'change form field is required',
			isPresent(this.formFields)
		);
    this.fetchChangeRelatedDetails.perform();
  }

  /**
   * Will get the planning field name from change form fields and map to the corresponding field.
   */
  mapPlanningFields() {
    this.planningFields = this.model.changePlanningFields?.map(field => {
      let fieldName = field.name;
      const planningField = {
        name: fieldName,
        description: field.description
      };

      if(fieldName.startsWith('cfp_')) {
        fieldName = `cf_${fieldName}`;
      }

      planningField.name = this.formFields.find(formField => formField.name === fieldName)?.label;
      return planningField;
    })
  }

  /**
   * @param {String} name 
   * @returns field name
   * Will fetch the corresponding field name for change form fields data
   */
  getField(name) {
    const formField = this.formFields.find(field => field.name === name);
    let label = formField?.label;

    if(name === 'created_at') {
      label = this.intl.t('fs.common.created_date');
    }
    const nameMap = {
      created_at: 'createdAt',
      change_type: 'changeType',
      agent: 'agentId'
    };
    let value;

    name = nameMap[name] || name;

    value = this.model.get?.(name) || this.model[name];

    if(name == 'createdAt') {
      value = moment(value).format(this.dateFormat);
    }
    else if(formField?.choices?.length) {
      const selectedChoice =  formField.choices.find(choice => choice.id == value);
      value = selectedChoice?.value;
    }
    else if(name == 'agentId') {
      const agent = this.agentsGroups.agents?.find(agent => agent.id == value);
      value = agent ? agent.fullName : '--';
    }

    return { label, value };
  }

  /**
   * Will get called whenever the current model get changed.
   */
  @action
  fetchAssociatedDetails() {
    this.fetchChangeRelatedDetails.perform();
  }
}

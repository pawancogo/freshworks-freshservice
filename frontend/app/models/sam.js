import DS from 'ember-data';
import attr from 'ember-data/attr';
import { memberAction } from 'ember-api-actions';
import { STATUSCODES, COMPLIANCECODES } from 'freshservice/constants/sam/sam-constants';
import { inject as service } from '@ember/service';
import { get, computed } from '@ember/object';
import { validator, buildValidations } from 'ember-cp-validations';
import { fragment } from 'ember-data-model-fragments/attributes';

const { Model, belongsTo } = DS;

const Validations = buildValidations({
  name: validator('presence', true),
  applicationType: validator('presence', true),
  workspaceId: validator('presence', true)
});

export default Model.extend(Validations, {
  intl: service(),
  currentAccount: service(),

  name: attr('string'),
  description: attr('string'),
  notes: attr('string'),

  insightsEnabled: attr('boolean'),

	softwareStatus: belongsTo('application-sync-status', { async: true }),

  installationCount: attr('number'),
  userCount: attr('number'),
  licenseCount: attr('number'),
  publisherId: attr('number'),
  publisherName:attr('string'),
  statusId: attr('number'),
  userId: attr('number'),
  managedById: attr('number'),
  directoryRefId: attr('number'),
  directoryRef: belongsTo('software'),
  createdAt: attr('date', { readOnly: true }),
  updatedAt: attr('date', { readOnly: true }),

  sources: attr(),
  status: attr({}),
  applicationType: attr({}),
  category: attr({}),
  contractValue: attr('number'),
  manufacturer: attr({}),
  licenseOverview: attr({}),
  managedBy: attr({}),
  additionalData: attr({}),
  directIntegrationName: attr('string'),
  workspaceId: attr('number'),
  workspace: belongsTo('workspace'),
  allowStatusChange: attr('boolean'),

  customField: fragment('fragments/sam/customField', {
    defaultValue() {
      return {
      }
    }
  }),

  complianceStatus: computed('licenseOverview.complianceStatus', function() {
    return this.get('licenseOverview.compliance_status') ? COMPLIANCECODES[this.get('licenseOverview.compliance_status')].value : COMPLIANCECODES[0].value;
  }),
  appStatus: computed('statusId', function() {
    if (get(this, 'statusId')) {
      return this.get('intl').t(STATUSCODES[get(this, 'statusId')].value);
    } else {
      return null;
    }
  }),

  // To be changed when using relationships
  // manufacturer: DS.belongsTo('manufacturer',{ async: false }),
  // category: DS.belongsTo('category', { async: false }),

	getAllInstallations: memberAction({
    path: 'installations',
    type: 'get',
    urlType: 'findRecord',
    before(attributes) {
      return attributes;
    }

  }),
  getAllLicenses: memberAction({
    path: 'licenses',
    type: 'get',
    urlType: 'findRecord',
    before(attributes) {
      return attributes;
    }
  }),
  // write a util that automatically pushes the value into store and add it in "after" hook
  getAllUsers: memberAction({
    path: 'users',
    type: 'get',
    urlType: 'findRecord',
    before(attributes) {
      return attributes;
    }
  }),

  addInstallation: memberAction({
    path: 'installations',
    type: 'post',
    urlType: 'findRecord',
    before(attributes) {
      return attributes;
    }
  }),

  getSummaryDetails: memberAction({
    path: 'summary',
    type: 'get',
    urlType: 'findRecord'
	})
});

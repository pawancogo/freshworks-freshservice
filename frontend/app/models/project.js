import Model from '@ember-data/model';
import attr from 'ember-data/attr';
import { get, computed } from '@ember/object';
import { reads } from '@ember/object/computed';
import { validator, buildValidations } from 'ember-cp-validations';

let Validations = buildValidations({
  startDate: validator('date', {
    onOrBefore: reads('model.endDate'),
    allowBlank: true
  }),

  endDate: validator('date', {
    onOrAfter: reads('model.startDate'),
    allowBlank: true
  }),
  name: validator('presence', true),
  ownerEmail: validator('presence', true),
	projectManager: validator('presence', true)
});

export default class ProjectModel extends Model.extend(Validations) {
  @attr('string') name;
  @attr('string') key;
  @attr('string') description;
  @attr('string') templateProjectId;

  @attr('date', { readOnly: true }) createdAt;
  @attr('iso-date') startDate;
  @attr('iso-date') endDate;
  @attr('date') actualStartDate;
  @attr('date') actualEndDate;

  @attr('string') priority;
  @attr('string') status;
  @attr('string') state;
  @attr('string') ownerEmail;

  @attr("number") ownerId;
  @attr() publicWorkspace;


  @attr() progress;
  @attr('number') projectCategory;
  @attr([]) userIds;
  @attr('boolean', { defaultValue: false }) templateFlag;

  @computed('projectCategory')
  get isBusiness() {
    return get(this, 'projectCategory') == 1;
  }

  @computed('projectCategory')
  get isSoftware() {
    return get(this, 'projectCategory') == 0;
  }
}

import Model, { attr } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';

const Validations = buildValidations({
  name: {
    validators: [
      validator('presence', {
        presence: true,
        ignoreBlank: false,
        messageKey: 'fs.validation.field_required'
      }),
      validator('length', {
        min: 1,
        max: 255
      })
    ]
  },
  businessCalendarId: {
    validators: [
      validator('presence', {
        presence: true,
        ignoreBlank: false,
        messageKey: 'fs.validation.field_required'
      })
    ]
  }
})

export default class WorkScheduleModel extends Model.extend(Validations) {

  @attr({}) members;
  @attr('string') name;
  @attr('boolean') isDefault;
  @attr('string') description;
  @attr('number') businessCalendarId;
  @attr('date', { readOnly: true }) createdAt;
  @attr('date', { readOnly: true }) updatedAt;
}
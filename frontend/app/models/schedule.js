import Model, { attr, hasMany } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';
import Copyable from 'ember-data-copyable';

const Validations = buildValidations({
    name: {
        validators: [
            validator('presence', {
                presence: true,
                ignoreBlank: true,
                messageKey: 'fs.validation.field_required',
            }),
            validator('length', {
                min: 1,
                max: 255
            }),
						validator('no-html')
        ]
    },
    description: validator('length', { min: 0, max: 1000 }),
    agentGroupId: validator('presence', {
        presence: true,
        messageKey: 'fs.validation.field_required',
    }),
    agentGroupName: validator('presence', true)
});

export default class ScheduleModel extends Model.extend(Copyable, Validations) {
    @attr('string', { defaultValue: null }) name;
    @attr('string', { defaultValue: null }) description;
    @attr('string') status;
    @attr('number', { defaultValue: null }) agentGroupId;
    @attr('string') agentGroupName;
    @attr('string') escalateTypeInOverlapcase;
		@attr('boolean') invalidNumbersPresent;
		@attr('raw') businessCalendar;

		@hasMany('escalation-policy', {inverse: 'schedule'}) escalationPolicies;
    @hasMany('shift') shifts;
}

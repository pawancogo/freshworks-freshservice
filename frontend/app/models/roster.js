import Model, { attr } from '@ember-data/model';
import { fragmentArray } from 'ember-data-model-fragments/attributes';
import { hasMany } from 'ember-data/relationships';
import Copyable from 'ember-data-copyable';
import { A } from '@ember/array';
import { validator, buildValidations } from 'ember-cp-validations';

const Validations = buildValidations({
    members: {
        validators: [
            validator('presence', {
                presence: true,
                messageKey: 'fs.validation.field_required',
            }),
            validator('length', {
                min: 1
            })
        ]
    }
});

export default class RosterModel extends Model.extend(Copyable, Validations) {
    @attr('string') rosterType;
    @attr('string', { defaultValue() { return 'DAILY' } }) rotationType;
    @attr('string', { defaultValue() { return 'HOURS' } }) customRotationType;
    @attr('number', { defaultValue() { return 1 } }) customRotationLength;
    @attr('string', { defaultValue() { return 'TWENTY4X7' } }) shiftRestrictionType;
    @attr('string', { defaultValue() { return 'MON' } }) handOffDay;
		@attr('string', { defaultValue() { return 1 } }) handOffDate;
    @attr('boolean') isFinal;
    @attr('boolean') isOverride;

    @hasMany('member') members;

    @fragmentArray('fragments/oncall-schedule/shift-time', {
        defaultValue() { 
            return A([])
        }
    }) shiftTimes;
    
    @hasMany('shift-event-override', { async: true }) shiftEventOverrides;

    @attr shiftEvents;

}
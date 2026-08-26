import Model, { attr } from '@ember-data/model';
import { computed } from '@ember/object';
import { validator, buildValidations } from 'ember-cp-validations';
import { belongsTo } from 'ember-data/relationships';
import moment from 'moment';

const Validations = buildValidations({
	overrideFrom:{
        validators: [
            validator('presence', true),
            validator('date', {
                before: computed('model.{overrideFrom,overrideTo}', function() { 
					return moment(this.model.overrideTo).isBefore(this.model.overrideFrom);
				}),
				message(type, value, obj ) {
					if (type === 'before') {
						obj.messageKey = 'fs.oncall_schedule.shift.before_end_date'
					}
				}
            })
        ]
    },
	overrideTo: validator('presence', true) 
});

export default class ShiftEventOverrideModel extends Model.extend(Validations) {
    @attr('date') overrideFrom;
    @attr('date') overrideTo;
    @attr('string') action;
    @belongsTo('user',{async: false} ) user;
}

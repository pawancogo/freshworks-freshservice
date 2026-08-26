import Fragment from 'ember-data-model-fragments/fragment';
import { attr } from '@ember-data/model';
import { alias } from '@ember/object/computed';

export default Fragment.extend({
    start_day: attr('string'),
    end_day: attr('string'),
    start_time: attr('string'),
    end_time: attr('string'),
    shift_restriction_type: attr('string'),

    //alias
    startDay:alias('start_day'),
    endDay:alias('end_day'),
    startTime:alias('start_time'),
    endTime:alias('end_time'),
    shiftRestrictionType:alias('shift_restriction_type'),
});

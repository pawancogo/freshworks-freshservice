import Model, { attr } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';
import { computed } from '@ember/object';

export const Validations = buildValidations({
    'client': validator('presence', {
        presence: true,
        disabled: computed('model.job', function(){
            return this.model.job === '-1';
        })
    }),
    'staff': validator('presence', {
        presence: true,
        disabled: computed('model.job', function(){
            return this.model.job === '-1';
        })
    }),
    'task': validator('presence', {
        presence: true,
        disabled: computed('model.job', function(){
            return this.model.job === '-1';
        })
    }),
    'job': validator('presence', {
        presence: true,
        disabled: computed('model.job', function(){
            return this.model.job === '-1';
        })
    }),
    'jobName': validator('presence', {
        presence: true,
        disabled: computed('model.job', function(){
            return this.model.job !== '-1';
        })
    }),
    'jobDescription': validator('presence', {
        presence: true,
        disabled: computed('model.job', function(){
            return this.model.job !== '-1';
        })
    })
});


export default class extends Model.extend(Validations) {
    @attr('string') client;
    @attr('string') staff;
    @attr('string') task;
    @attr('string') job;
    @attr('string') jobName;
    @attr('string') jobDescription;
}
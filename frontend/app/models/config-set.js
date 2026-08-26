import Model, { attr, belongsTo } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';
import { computed } from '@ember/object';// eslint-disable-line

const Validations = buildValidations({
    name: {
        validators: [
            validator('presence', {
                presence: true,
                allowBlank: false
            }),
            validator('length', {
                min: 1,
                max: 100
            })
        ]
    },
    description: {
        validators: [
            validator('length', {
                max: 255
            })
        ]
    },
    targetInstanceId: validator('presence', true),
    targetWorkspaceId: validator('presence', {
        presence: computed('model.isMigratePage', function(){
            return Boolean(this.model.isMigratePage);
        })
    })
});

export default class ConfigSetModel extends Model.extend(Validations) {
    @attr('string') name;
    @attr('string') description;
    @attr('number') targetInstanceId;
    @attr('number') targetWorkspaceId;

    @attr('string') operationType;
    @attr('string') status;

    @attr('number', { readOnly: true }) targetAccountId;
    @attr('string', { readOnly: true }) targetAccountName;
    @attr('raw', { readOnly: true }) targetWorkspace;
    
    @attr('number', { readOnly: true }) updatedBy;
    @attr('date', { readOnly: true }) createdAt;

    @belongsTo('user') updatedBy;
}

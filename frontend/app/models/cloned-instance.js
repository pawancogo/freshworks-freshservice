import Model, { attr, belongsTo } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';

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
    }
});

export default class ClonedInstanceModel extends Model.extend(Validations) {
    @attr('string') name;
    @attr('string') description;
    @attr('number') sourceAccountId;

    @attr('string', { readOnly: true }) status;
    
    @attr('number', { readOnly: true }) lastSyncBy;
    @attr('date', { readOnly: true }) lastSyncAt;
    @attr('number', { readOnly: true }) createdBy;
    @attr('date', { readOnly: true }) createdAt;
    @attr('date', { readOnly: true }) updatedAt;

    @attr('date', { readOnly: true, defaultValue: null }) deletion_scheduled_at;

    @attr('raw', { readOnly: true }) clonedAccount;

    @belongsTo('user') lastSyncBy;
    @belongsTo('user') createdBy;
}

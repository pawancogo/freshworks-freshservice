import Model, { attr } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';

const Validations = buildValidations({
    employee: validator('presence', true),
    customer: validator('presence', true),
    service: validator('presence', true),
    description: validator('presence', true)
});

export default class extends Model.extend(Validations) {
    @attr('string') employee;
    @attr('string') customer;
    @attr('string') service;
    @attr('string') description;
}
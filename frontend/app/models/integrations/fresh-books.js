import Model, { attr } from "@ember-data/model";
import { validator, buildValidations } from 'ember-cp-validations';


export const validations = buildValidations({
  staff: validator('presence', true),
  client: validator('presence', true),
  service: validator('presence', true),
  project: validator('presence', true)
});

export default class extends Model.extend(validations) {

  @attr('string') staff;
  @attr('string') client;
  @attr('string') service;
  @attr('string') project;
}
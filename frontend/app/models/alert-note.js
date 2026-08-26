import DS from 'ember-data';
import { buildValidations, validator } from 'ember-cp-validations';
import Copyable from 'ember-data-copyable';

const { Model, attr } = DS;

const Validations = buildValidations({
	description: [
		validator('presence', true),
		validator('rich-text-validator', {
			messageKey: 'fs.validation.required'
		})
	],
});

/**
	Alert Note Model

	@description This model is used when adding notes to alerts
	@module Models
	@public
 */

export default class AlertNoteModel extends Model.extend(Copyable, Validations) {
	@attr('string') description;
	@attr('date') createdAt;
	@attr('date') updatedAt;
	@attr('number') createdBy;
	@attr('number') alertId;
}

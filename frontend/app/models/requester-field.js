import Model, { attr } from '@ember-data/model';

export default class RequesterField extends Model {
	@attr('string') name;

	// @attr('string') label;
	// @attr('string') type;
	// @attr('boolean') default;
	// @attr('number') position;
	// @attr('string') labelForRequesters;
	// @attr('boolean') displayedForRequesters;
	// @attr('boolean') requestersCanEdit;

	@attr('boolean') requiredForAgents;

	// @attr('boolean') requiredForRequesters;
	// @attr('boolean') editableInSignup;
	// @attr() choices;
	// @attr('date', { readOnly: true }) createdAt;
	// @attr('date', { readOnly: true }) updatedAt;
}

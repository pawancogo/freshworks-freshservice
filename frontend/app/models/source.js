import Model, { attr } from '@ember-data/model';

export default class SourceModel extends Model {

	/**
	 * @description: This is to denote the authorisation type (header/params)
	 * @type: String
	 */
	@attr('string') authType;

	@attr('date')	createdAt;

	/**
	 * @description: Description of the monitoring tool
	 * @type: String
	 */
	@attr('string') description;

	@attr('string') name;

	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) payload;

	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) payloadMappings;

	@attr('number') position;

	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) severityMappings;

	@attr('date') updatedAt;

	get icon() {
		return (this.name || '').split(' ').join('-').split('.').join('-').toLowerCase();
	}

	get isCustomTool() {
		return (this.name === "Email" || this.name === "Webhook")
	}
}

import Model, { attr } from '@ember-data/model';

export default class Vendor extends Model {
    @attr('string') name;
    @attr('string') description;
    @attr('date', { readOnly: true }) createdAt;
    @attr('date', { readOnly: true }) updatedAt;
		@attr() address;
		@attr('string') contactName;
		@attr('string') email;
		@attr('string') phone;
		@attr('string') mobile;
}

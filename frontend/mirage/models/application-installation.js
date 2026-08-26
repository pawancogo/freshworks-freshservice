import { Model } from 'ember-cli-mirage';
import attr from 'ember-data/attr';

export default Model.extend({
	version: attr('number'),
	asset: attr({}),
	user: attr({}),
	department: attr({})
});

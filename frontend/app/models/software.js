import DS from 'ember-data';
import attr from 'ember-data/attr';

const { Model } = DS;

export default Model.extend({
	logoUrl: attr('string')
});

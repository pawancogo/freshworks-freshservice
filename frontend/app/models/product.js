import DS from 'ember-data';
const { Model,attr } = DS;

export default Model.extend({
	name: attr('string'),
	manufacturer: attr('string'),
	status: attr('string'),
	descriptionText: attr('string'),
	modeOfProcurement: attr('string')
});

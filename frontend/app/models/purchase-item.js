import DS from 'ember-data';

const {
	Model,
	belongsTo,
	attr,
} = DS;

export default Model.extend( {
	purchaseOrder: belongsTo('purchaseOrder'),
	itemType: attr('number'),
	itemName: attr('string'),
	description: attr('string'),
	cost: attr('number'),
	quantity: attr('number'),
	taxPercentage: attr('number'),
	totalCost: attr('number'),
	createdAt: attr('string'),
	updatedAt: attr('string')
});

import Model, { attr, belongsTo } from '@ember-data/model';

export default class AssociatedImpactedServiceModel extends Model {
	@belongsTo("service") service;
	
	@attr("number") ticketId;
	@attr("number") changeId;
} 
import Model, { attr } from '@ember-data/model';

export default class Connection extends Model {
	@attr('number') installedApplicationId;
	@attr('auto-complete') credentialsStoreId; //since it's lookup, based on user selected obj, we are assigning to this attr, but we need to send the id of it, So we need auto-complete transforms 
	@attr('string') connectionName;
	@attr('string') hostName;
	@attr('string') orgName;
	@attr('string') connectionStatus;
	@attr('string') displayStatus;
}

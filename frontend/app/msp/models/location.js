import { attr, belongsTo } from '@ember-data/model';
import Location from 'freshservice/models/location';

export default class MSPLocation extends Location {
	@attr('string') addressline;
	@attr('string') country;
	@attr('string') state;
	@attr('string') city;
	@attr('string') zipcode;

  @belongsTo('workspace', { async: false }) client;
}
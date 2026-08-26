import Model, { attr } from '@ember-data/model';

export default class DayPassActivity  extends Model {
	@attr({}) actor;
	@attr('string') action;
	@attr('string') content;
	@attr('string') createdAt;
	@attr('string') startToken;
}
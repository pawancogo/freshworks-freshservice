import Model, { attr } from '@ember-data/model';

export default class Contract extends Model {
	@attr('string') name;
	@attr('string') contractId;
	@attr('number') licenseType;
	@attr('number') licenseCount;
	@attr('string') requesterName;
	@attr('string') createdAt;
}

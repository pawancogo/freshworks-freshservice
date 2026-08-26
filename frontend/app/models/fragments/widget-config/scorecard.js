import Config from 'freshservice/models/fragments/widget-config/config';
import { attr } from '@ember-data/model';

export default class ScoreCard extends Config.extend() {
	@attr('string') filterId;
	@attr('string', { defaultValue: 'white' }) color;
	@attr('string') subFilterId;
	@attr('string') subModuleType;
	
	// thresholdMin property is used for Critical count
	@attr('number') thresholdMin; 

	@attr('number') thresholdAlert;
}

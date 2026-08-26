import Fragment from 'ember-data-model-fragments/fragment';
import { fragment } from 'ember-data-model-fragments/attributes';
import { SLACK_PUBLISH_OPTIONS } from 'freshservice/constants/dashboard/announcement-widget';
import { attr } from '@ember-data/model';

export default class AdditionalConfig extends Fragment {
	@fragment('fragments/announcement/slack', {
		defaultValue:{
			channel_ids:[],
			send_as: null,
			publish_type: SLACK_PUBLISH_OPTIONS.BOT
		}
	}) slack;

	@attr('boolean', { defaultValue: true }) email_all_audience;
}

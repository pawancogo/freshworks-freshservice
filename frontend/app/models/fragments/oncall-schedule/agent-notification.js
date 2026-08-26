import Fragment from 'ember-data-model-fragments/fragment';
import { attr } from '@ember-data/model';

export default class AgentNotification extends Fragment {
	@attr('string') updatedBy;
	@attr('date') updatedAt;
	@attr('date') acknowledgedAt;
	@attr('raw') user;
	@attr('raw') status;
}
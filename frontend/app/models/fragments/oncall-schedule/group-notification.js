import Fragment from 'ember-data-model-fragments/fragment';
import { attr } from '@ember-data/model';

export default class GroupNotification extends Fragment {
  @attr('number') group_id;
  @attr('number') schedule_id;
  @attr('boolean') responder_group;
	@attr('string') updatedBy;
	@attr('date') updatedAt;
	@attr('string') acknowledgedBy;
	@attr('date') acknowledgedAt;
	@attr('raw', {
		defaultValue() {
			return null;
		}
	}) status;
	@attr('raw',{
		defaultValue() {
			return []
		}
	}) shifts;
}
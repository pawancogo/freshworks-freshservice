import Controller from '@ember/controller';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class CalendarWorkController extends Controller {
	queryParams = ['entity_type', 'agent_group_tab', 'user_id', 'group_id', 'cache'];
	entity_type = null;
	user_id = null;
	group_id = null;
	agent_group_tab = null;
	cache = null;

	@service router;

	@action
	updateTransitionState(params) {
		this.router.transitionTo(params);
	}
}

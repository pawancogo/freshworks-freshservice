import Controller from '@ember/controller';
import { action } from '@ember/object';

export default class LeaderboardAgentsController extends Controller {
	queryParams = [ 'group_id', 'workspace_id' ];

	group_id = null;

	@action
	routeToSelfWithParams(params) {
		this.send('updateParams', params);
	}
}

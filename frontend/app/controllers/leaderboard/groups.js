import Controller from '@ember/controller';
import { action } from '@ember/object';

export default class LeaderboardGroupsController extends Controller {
	queryParams = [ 'workspace_id' ];

	@action
	routeToSelfWithParams(params) {
		this.send('updateParams', params);
	}
}

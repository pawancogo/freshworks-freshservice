import Controller from '@ember/controller';
import { action, set } from '@ember/object';

export default class AdminSlackSettingsController extends Controller {
	/**
	 * setup=true - setup initial configs after install by using stepper modal / notification modal
	 * workspace_id=<workspace_id> - Slack workspace id that recently added / installed is passed here
	 */
	queryParams = ['setup', 'workspace_id'];
	setup = false;
	workspace_id = null;

	@action
	resetSetupParams(){
		set(this, 'setup', false);
		set(this, 'workspace_id', null);
	}
}

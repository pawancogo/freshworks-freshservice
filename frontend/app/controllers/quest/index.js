import Controller from '@ember/controller';
import { action, set } from '@ember/object';

export default class QuestIndexController extends Controller {
	queryParams = [ 'filter', 'workspace_id' ];

  @action
  setQueryParam(key, value) {
    set(this, key, value);
  }
}

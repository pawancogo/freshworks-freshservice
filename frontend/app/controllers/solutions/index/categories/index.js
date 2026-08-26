import Controller from '@ember/controller';
import { action, set } from '@ember/object';

export default class IndexController extends Controller {
		queryParams = ['dir', 'sort_by', 'page', {status: {scope: 'controller'}}, {review_status: {scope: 'controller'}}];
		page = 1;
		dir = 'desc';
		sort_by = null;
		status = null;
		review_status = null;

		@action
		resetSearchTextFn(){
			//This is not working without set
		set(this, 'searchText', '');
		}
}

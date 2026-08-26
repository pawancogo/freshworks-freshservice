import Controller from '@ember/controller';

export default class ClientsShowController extends Controller {
	queryParams =  ['current_tab', 'per_page', 'page', 'order_by', 'order_type', 'selected_item', 'state'];
}

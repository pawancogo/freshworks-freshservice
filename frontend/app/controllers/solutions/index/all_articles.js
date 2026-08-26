import Controller from '@ember/controller';

export default class AllArticleController extends Controller {
		/**
		 * status and review_status are scoped to the controller to avoid inconsistencies with the query
		 * params sticky behaviour in Ember when navigating between routes
		 * NOTE: The same is done in the categories and folders controller as well.
		 * @ref https://guides.emberjs.com/release/routing/query-params/#toc_sticky-query-param-values
		 * */
    queryParams = ['dir', 'sort_by', 'page', {status: {scope: 'controller'}}, {review_status: {scope: 'controller'}}];
    page = 1;
    dir = 'asc';
    sort_by = null;
    status = null;
    review_status = null;
}

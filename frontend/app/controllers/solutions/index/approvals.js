import Controller from '@ember/controller';
import { get } from '@ember/object';

export default Controller.extend({
	queryParams: ['page', 'filter'],
	page: 1,
	filter: 'assigned_approvals',
	actions: {
		onPageChange(page) {
			this.transitionToRoute("solutions.index.approvals", { queryParams: { page: page, filter: get(this, 'filter') } });
		}
	}
});

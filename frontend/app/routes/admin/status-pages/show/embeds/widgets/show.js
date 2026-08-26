import Route from '@ember/routing/route';

export default class StatusPagesShowEmbedsWidgetsShow extends Route {
	async model(params) {
		const statusPageModel = this.modelFor('admin.status-pages.show');
		const widgetModel = await this.store.findRecord('status-page/widget', params.id, {
			reload: true,
			adapterOptions: {
				statusPageId: statusPageModel.id
			}
		});
		return {
			widgetModel,
			statusPageModel
		}
	}
}

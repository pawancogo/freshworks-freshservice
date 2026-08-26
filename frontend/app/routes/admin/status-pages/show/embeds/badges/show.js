import Route from '@ember/routing/route';

export default class StatusPagesShowEmbedsBadgesShow extends Route {
	async model(params) {
		const statusPageModel = this.modelFor('admin.status-pages.show');
		const badgeModel = await this.store.findRecord('status-page/badge', params.id, {
			reload: true,
			adapterOptions: {
				statusPageId: statusPageModel.id
			}
		});
		return {
			badgeModel,
			statusPageModel
		}
	}
}

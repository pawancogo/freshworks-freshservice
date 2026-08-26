import Route from '@ember/routing/route';

export default class StatusPagesShowCustomizationCustomStatus extends Route {
	async model() {
		const statusPageModel = this.modelFor('admin.status-pages.show');
		await Promise.all([
			statusPageModel.hasMany('disruptionStatuses').reload(),
			statusPageModel.hasMany('statusesLimits').reload(),
		]);
		return statusPageModel;
	}
}

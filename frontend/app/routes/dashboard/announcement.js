import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class DashboardIndexRoute extends Route {

	@service store;
	@service dashboard;
	@service currentAccount;

    announcementId = null;

	async model (params) {
        // TODO: As of now we are redirecting it to default dashboard.
        // We need to fix it one the localstore implementation has done.
		let dashboard = await this.store.findRecord('dashboard', 'default', {
            reload: true,
            includeId: false,
            adapterOptions: {
			    defaultDashboard: true
            }
        })
		.catch(() => {
			this.error = true;
			this.flashMessages.danger('failed to load dashboard');
		});

        return {
            dashboard,
            announcementId : params.id
        }
	}
}

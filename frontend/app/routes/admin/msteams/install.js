import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
export default class MsteamsInstallRoute extends Route{
	@service intl;
	@service currentAccount;

	model(){
		/* eslint-disable ember/no-controller-access-in-routes */
		const parentController = this.controllerFor('admin.msteams');
		return parentController.model;
	}
}

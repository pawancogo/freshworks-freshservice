import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { TFS_V2_FLAG } from 'freshservice/constants/admin/tfs-constants';

export default class AdminFreddyFeaturesFieldSuggesterRoute extends Route {
	@service currentAccount;

	beforeModel() {
		if (this.currentAccount.hasTempFeature(TFS_V2_FLAG)) {
			this.transitionTo('admin.freddy-features');
		}
	}

}

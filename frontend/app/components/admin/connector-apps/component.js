import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class AdminConnectorAppsComponent extends Component {
	@service currentAccount;
	@service currentUser;
    @service intl;

	get canShowPurchaseTasks() {
		return this.currentUser.hasAbility('manage_account');
	}

    get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.connector_apps.title"),
				testId: 'connector-apps-title'
			}
		];
	}
}

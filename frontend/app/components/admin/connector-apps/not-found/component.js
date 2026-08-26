import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class AdminConnectorAppsNotFoundComponent extends Component {
    @service intl;

    get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.connector_apps.title"),
				testId: 'connector-apps-title'
			}
		];
	}
}

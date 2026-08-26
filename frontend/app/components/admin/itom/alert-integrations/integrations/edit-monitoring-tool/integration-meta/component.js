import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import translatePaths from 'freshservice/utils/translate-path-value';
import { ALERT_INTEGRATION_DETAILS_DYNAMIC_FORM } from 'freshservice/constants/ams/integration';

export default class AlertIntegrationEditIntegrationIntegrationMetaComponent extends Component {

	formScope = { showErrorMessage: true };

	@service intl;

	@tracked formSchema = {};


	constructor() {
		super(...arguments);
		this.formSchema = ALERT_INTEGRATION_DETAILS_DYNAMIC_FORM;
		translatePaths(this.formSchema, this.intl);
	}

}

import Component from '@glimmer/component';
import { action, set, get } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from "ember-concurrency";
import { URL_END_POINTS } from 'freshservice/constants/mkp-integrations/time-entry-apps/harvest'

const APP_NAME = 'harvest';

/* Data structures
	client = [{id: 123, name: test}]
	project[clientId] = [{name: , id: },{name: , id: }]
	task[projectId] = [{id:, name:, },{id:, name:, }]
*/

export default class HarvestLoginForm extends Component {
	@service fetch;
	@service flashMessages;
	@service intl;
	@service v1Api;
	@tracked harvestLoginModel = this.args.harvestLoginModel;
	@tracked loginErrorModel = {}
	// @tracked loginHarvest = this.args.loginHarvest;
	// @tracked loginErrorModel = this.args.loginErrorModel;
	@tracked getIntegratedItem = this.args.getIntegratedItem;
	@tracked constructHarvestFields = this.args.constructHarvestFields;



	//Start of Login Module Functions
	@(task(function* () {
		if (this.validateInputs()) {
			return;
		}
		yield this.userCredentialsUpdate();
		this.args.updateLoginState();
		this.getIntegratedItem();
		yield this.constructHarvestFields.perform(true);
		this.args.toggleForm();	
	}).drop()) loginHarvest;

	validateInputs() {
		let fields = ['username', 'password'];
		let hasErrors = false;
		fields.forEach(element => {
			if (get(this.harvestLoginModel, element) == undefined || get(this.harvestLoginModel, element).length === 0) {
				hasErrors = true;
				let error = { error: true, message: this.intl.t('fs.validation.required') };
				set(this.loginErrorModel, element, error);
			}
		});
		return hasErrors;
	}

	async userCredentialsUpdate() {
		let bodyJson = {};
		bodyJson["credentials"] = {
			"username": this.harvestLoginModel.username,
			"password": btoa(this.harvestLoginModel.password), //Encode to base64
			"app_name": APP_NAME
		};

		let options = {
			method: URL_END_POINTS.loginUrl.method,
			body: bodyJson
		};
		let loginURL = this.intl.formatMessage(URL_END_POINTS.loginUrl.rest_url, { domain: this.v1Api.domain })

		try {
			let res = await this.fetch.request(loginURL, options, true);
			return res;
		} catch (err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@action
	updatePassword(event) {
		this.harvestLoginModel.password = event.target.value;
	}
	// End of login Module Functions
}
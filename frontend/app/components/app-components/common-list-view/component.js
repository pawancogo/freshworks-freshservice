import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

/**
 * @class CommonListView
 *
 *  Currently used in
 *  /components/module-employees/onboarding-requests/list/template.hbs
 *  /components/module-employees/offboarding-requests/list/template.hbs
 *
 *
 *  i.e all required sections currently available with problems list view.
 */
export default class CommonListView extends Component {
  @service intl;
	@service store;
	@service flashMessages;

	@tracked showConfirmationModal = false;
	@tracked requestType;
	@tracked selectedRows;

  context = this.args.context;
  moduleConfig = this.context.moduleConfig;

  get tModulePluralCapitalized() {
    return this.intl.t(`fs.modules.${this.moduleConfig.modulePluralCapitalized}`);
  }

	get isDataLoading() {
		return this.args.context.fetchModelContent.isRunning;
	}

	@action
	confirmBulkAction(selectedRows, requestType) {
		this.showConfirmationModal = true;
		this.selectedRows = selectedRows;
		this.requestType = requestType;
	}

	@action
	hideConfirmationModal() {
		this.showConfirmationModal = false;
	}
}

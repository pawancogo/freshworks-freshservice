import Component from '@glimmer/component';
import translatePaths from 'freshservice/utils/translate-path-value';

import { A } from '@ember/array';
import { isPresent } from '@ember/utils';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { action, set, setProperties, get } from '@ember/object';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';
import { ADMIN_SETTINGS, IT_AGENT, BUSINESS_AGENT } from 'freshservice/constants/workload-admin-settings';

export default class AdminWorkloadManagementComponent extends Component {
	contents = ADMIN_SETTINGS.CONTENTS;
	roles = ADMIN_SETTINGS.ROLES;
	allocationLevels = ADMIN_SETTINGS.ALLOCATION_LEVELS;
	learn_more = ADMIN_SETTINGS.LINKS.SOLUTION_ARTICLE;
	wlm_disable_info_mappings = ADMIN_SETTINGS.WLM_DISABLE_INFO_MAPPINGS;

	@service store;
	@service intl;
	@service fetch;
	@service flashMessages;
	@service currentAccount;
	@service('workload') workloadService;

	@tracked model = {};
	@tracked accountRoles;
	@tracked adminId;
	@tracked hasDirtyAttributes = false;
	@tracked isValid;
	@tracked overviewPopup = false;
	@tracked isDisableConfirmationActive = false;
	@tracked deleteWorkflowState = true;

	constructor() {
		super(...arguments);
		this.handleDataForUI(this.args.workloadSettings);
		translatePaths(ADMIN_SETTINGS, this.intl);
	}

	get sideNavMapping() {
		return A([
			{
				title: this.intl.t('fs.workload.admin_settings.admin_settings_section_title_1'),
				name: 'planning_dates',
				hasAccess: this.currentAccount.hasFeature('workflow')
			},
			{
				title: this.intl.t('fs.workload.admin_settings.admin_settings_section_title_2'),
				name: 'workload_levels',
				hasAccess: true
			},
			{
				title: this.intl.t('fs.workload.admin_settings.admin_settings_section_title_3'),
				name: 'roles_permissions',
				hasAccess: true
			}
		]).filterBy('hasAccess')
	}

	checkValidations() {
		let lowWorkload = this.model.allocationLevels.low_workload;
		let highWorkload = this.model.allocationLevels.high_workload;
		if (isPresent(lowWorkload.percentage) && isPresent(highWorkload.percentage)) {
			if (highWorkload.inclusive === 'true' && lowWorkload.inclusive === 'true' && +highWorkload.percentage > +lowWorkload.percentage) {
				this.isValid = true;
			} else if ((highWorkload.inclusive === 'false' || lowWorkload.inclusive === 'false') && +highWorkload.percentage >= +lowWorkload.percentage) {
				this.isValid = true;
			} else {
				this.isValid = false;
			}
		} else {
			this.isValid = false;
		}
	}

	handleDataForUI(response) {
		let allocationLevels = response.workload_settings.allocation_levels;
		setProperties(allocationLevels, {
			'low_workload.inclusive': allocationLevels.low_workload.inclusive.toString(),
			'high_workload.inclusive': allocationLevels.high_workload.inclusive.toString()
		});
		this.model = { allocationLevels };
	}

	handleDataForAPI() {
		let allocation_levels = {
			low_workload: {
				inclusive: this.model.allocationLevels.low_workload.inclusive === 'true' ? true : false,
				percentage: Math.round(+this.model.allocationLevels.low_workload.percentage)
			},
			high_workload: {
				inclusive: this.model.allocationLevels.high_workload.inclusive === 'true' ? true : false,
				percentage: Math.round(+this.model.allocationLevels.high_workload.percentage)
			}
		}
		return { allocation_levels };
	}

	handleErrorMessages(errorResponse) {
		if (errorResponse?.errors?.[0]?.message) {
			this.flashMessages.danger(errorResponse.errors[0].message);
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@task(function* () {
		try {
			yield this.workloadService.toggleWorkloadManagementFeature(false, this.deleteWorkflowState);
			this.isDisableConfirmationActive = false;
			this.args.setWorkload(false);
			window.location.reload(true);
		} catch {
			this.flashMessages.danger(this.intl.t('fs.workload.admin_settings.disable_error'), { timeout: 5000 });
		}
	}).restartable() disableWorkloadManagement;

	@task(function* () {
		try {
			this.accountRoles = yield this.fetch.request('/api/_/roles', {}, true).then(res => { return res.json() });
			let itAgent = this.accountRoles['roles'].find(function (item) {
				return item['default_name'] === IT_AGENT && item['default'];
			});
			if (itAgent) {
				this.adminId = itAgent['id'];
			} else {
				this.adminId = this.accountRoles['roles'].find(function (item) {
					return item['default_name'] === BUSINESS_AGENT && item['default'];
				})['id'];
			}
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable() getAdminRole;

	@task(function* () {
		try {
			let response = yield this.fetch.request('workload/settings', {
				method: 'PUT',
				body: this.handleDataForAPI()
			});
			this.handleDataForUI(response);
			this.flashMessages.success(this.intl.t('fs.applications.list.update_success'));
			openUrl('admin_home');
		} catch (errorResponse) {
			this.handleErrorMessages(errorResponse);
		}
	}).restartable() saveWorkloadSettings;

	@action
	isVisible(level) {
		if (this.model?.allocationLevels && level === 'optimal-workload') {
			let allocationLevels = this.model.allocationLevels;
			let lowPercentage = allocationLevels.low_workload.inclusive === 'true' ? +allocationLevels.low_workload.percentage : +allocationLevels.low_workload.percentage - 1;
			let highPercentage = allocationLevels.high_workload.inclusive === 'true' ? +allocationLevels.high_workload.percentage : +allocationLevels.high_workload.percentage + 1;
			return (highPercentage - lowPercentage) > 1;
		} else {
			return true;
		}
	}

	@action
	updateValue(model, property, value) {
		if (model?.allocationLevels && get(model, property) !== value) {
			set(model, property, value);
			this.hasDirtyAttributes = true;
			this.model = model;
		}
	}

	@action
	saveSetting() {
		this.checkValidations();
		if (this.isValid) {
			this.saveWorkloadSettings.perform();
		}
		else {
			this.flashMessages.danger(this.intl.t('fs.workload.allocations.error'));
		}
	}

	@action
	cancelSetting() {
		openUrl('admin_home');
	}
}

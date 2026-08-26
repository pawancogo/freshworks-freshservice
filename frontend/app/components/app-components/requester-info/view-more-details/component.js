import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { CTI } from 'freshservice/constants/widgets-sidebar/common';
import { reads } from 'macro-decorators';

export default class RequesterInfoViewMoreDetails extends Component {
	@service store;
	@service fetch;
	@service v1Api;
	@service nativeIntegration;
	@service exceptionHandler;

	@reads('args.ticketModel') ticketModel;
	@reads('args.user') user;

	@tracked isNativeCtiClickToDialEnabled = false;
	@tracked isMkpCtiDialerEnabled = false;
	@tracked showRequesterProfileSlider = false;
	@tracked reportingManager;

	ticketModuleId = 1;
	clickToDial = '1';
	requesterInfoViewMoreTriggerId = 'view-more-requester-info';

	constructor() {
		super(...arguments);

		this.initializeNativeCtiDialerEnabled();
		this.initializeMkpCtiDialerEnabled();
		if (this.user.reportingManagerId) {
			this.getReportingManagerDetails.perform();
		}
	}

	get clickToDialEnabled() {
		return this.isNativeCtiClickToDialEnabled || this.isMkpCtiDialerEnabled;
	}

	@task(function* () {
		this.reportingManager = yield this.store.findRecord(
			'user',
			this.user.reportingManagerId
		);
	})
	getReportingManagerDetails;

	@(task(function* () {
		let resources = yield this.nativeIntegration.getIntegratedResourcesData(
			CTI,
			this.ticketModuleId,
			this.ticketModel.id
		);
		this.isNativeCtiClickToDialEnabled =
			resources.widget_data.app_info.configs.click_to_dial === this.clickToDial;
	}).drop())
	fetchCTIData;

	@action
	onClickViewMoreDetails() {
		this.showRequesterProfileSlider = true;
	}

	@action
	enableMkpCtiDialer() {
		this.isMkpCtiDialerEnabled = true;
	}

	@action
	initializeNativeCtiDialerEnabled() {
		if (
			this.nativeIntegration.installedApps &&
			this.nativeIntegration.isAppInstalled(CTI)
		) {
			this.fetchCTIData.perform();
		}
	}

	@action
	initializeMkpCtiDialerEnabled() {
		if (window.triggerMkpCtiDialer) {
			this.enableMkpCtiDialer();
		} else {
			window.addEventListener('mkpCtiAppLoaded', this.enableMkpCtiDialer);
		}
	}

	@action
	toggleNativeCTIPopup() {
		let url = `${this.v1Api.domain}/integrations/cti/screen_pop/click_to_dial`;
		let params = {
			requester_number: this.user.phoneNumber,
			ticket_id: this.ticketModel.id,
		};

		this.fetch
			.request(
				url,
				{
					method: 'POST',
					body: params,
				},
				true
			)
			.catch((e) => {
				this.exceptionHandler.handleException(e)
			});
	}

	@action
	triggerMkpCtiDialer() {
		const data = {
			id: this.user.id,
			number: this.user.phoneNumber,
		};
		window.triggerMkpCtiDialer(data);
	}

	@action
	toggleCTIPopup() {
		if (this.isNativeCtiClickToDialEnabled) {
			this.toggleNativeCTIPopup();
		} else if (this.isMkpCtiDialerEnabled) {
			this.triggerMkpCtiDialer();
		}
	}

	@action
	onCloseRequesterProfileSlider() {
		this.showRequesterProfileSlider = false;
	}
}

import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, computed } from '@ember/object';
import { isEmpty } from '@ember/utils';
import { throttle } from '@ember/runloop';
import { addListener, removeListener } from '@ember/object/events';

import { RTS_EVENT_NAMES } from 'freshservice/constants/services/common';

export default class ModuleServiceListAutoRefreshComponent extends Component {

	@service intl;
	@service router;
	@service('sockets.service-auto-refresh-rts') serviceAutoRefresh;

	eventCallback = () => { this.onServicesUpdatedChange() };

	@computed('serviceAutoRefresh.{updateServicesToOperational.length,updatedServicesToNeedsAttention.length}')
	get showAutoRefreshNotification() {
		return !isEmpty(this.serviceAutoRefresh.updateServicesToOperational)
			|| !isEmpty(this.serviceAutoRefresh.updatedServicesToNeedsAttention);
	}

	@computed('serviceAutoRefresh.{updateServicesToOperational.length,updatedServicesToNeedsAttention.length}')
	get notifications() {
		return [
			{ count: this.serviceAutoRefresh.updateServicesToOperational.length, label: this.operationalLabel },
			{ count: this.serviceAutoRefresh.updatedServicesToNeedsAttention.length, label: this.needsAttentionLabel },
		];
	}

	get operationalLabel() {
		const count = this.serviceAutoRefresh.updateServicesToOperational.length
		const key = this.cardinality(count);
		return this.intl.t(`fs.services.auto_refresh.operational.${key}`);
	}

	get needsAttentionLabel() {
		const count = this.serviceAutoRefresh.updatedServicesToNeedsAttention.length;
		const key = this.cardinality(count);
		return this.intl.t(`fs.services.auto_refresh.need_attention.${key}`);
	}

	get hasNotifications() {
		return this.serviceAutoRefresh.updateServicesToOperational.length > 0 || this.serviceAutoRefresh.updatedServicesToNeedsAttention.length > 0;
	}

	cardinality(count) {
		return count > 1 ? 'plural' : 'singular';
	}

	onServicesUpdatedChange() {
		if (this.hasNotifications) {
			throttle(this, this.args.onServiceUpdated, {
				needs_attention: this.serviceAutoRefresh.updatedServicesToNeedsAttention,
				operational: this.serviceAutoRefresh.updateServicesToOperational
			}, 1000, false);
		}
	}

	constructor() {
		super(...arguments);

		this.serviceAutoRefresh.initializeRTSConnection();
		this.router.on('routeWillChange', this, this.serviceAutoRefresh.resetAction);
		this.healthUpdatedEventListener(true);
	}

	healthUpdatedEventListener(isAdd) {
		const method = isAdd ? addListener : removeListener;
		method.call(this, this.serviceAutoRefresh, RTS_EVENT_NAMES.service_health_update, this.eventCallback);
	}

	@action
	refreshServiceList() {
		this.args.onAutoRefreshReload();
		this.serviceAutoRefresh.resetAction();
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.router.off('routeWillChange', this, this.serviceAutoRefresh.resetAction);
		this.healthUpdatedEventListener();
		this.serviceAutoRefresh.closeRTSConnection(true);
	}

}

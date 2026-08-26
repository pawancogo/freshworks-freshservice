import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { sendEvent } from '@ember/object/events';

import ServiceAutoRefreshRtsBase from 'freshservice/services/sockets/service-auto-refresh-rts-base';
import { HEALTH_STATUS_ENUM, RTS_EVENT_NAMES } from 'freshservice/constants/services/common';

/**
 * @class ServiceAutoRefreshRtsService
 *
 * @description Extends 'ServiceAutoRefreshRtsBase' class, which has RTS inited internally via SocketActionsRts class
 */
export default class SocketsServiceAutoRefreshRtsService extends ServiceAutoRefreshRtsBase {

	/**
	 * Unique channel name for the Services
	 */
	autoRefreshChannelName = 'fs_services';

	/**
	 * List of newly created and updated services
	 */
	@tracked updateServicesToOperational = A([]);
	@tracked updatedServicesToNeedsAttention = A([]);

	/**
	 * Resets existing services notifications (used when refreshing via icon)
	 *
	 * @public
	 * @method resetAction
	 */
	resetAction() {
		this.updateServicesToOperational = A([]);
		this.updatedServicesToNeedsAttention = A([]);
	}

	/**
	 * Updates services notifications based on type
	 *
	 * @private
	 * @method _updateServiceNotification
	 * @param {Object} data {notification_type, actor, object, id, account_id, extra: {}}
	 */
	updateNotification({ notification_type, extra }) {
		const extraObj = extra && JSON.parse(extra) || {};
		const serviceDisplayId = extraObj.service_display_id;
		const eventHealthUpdate =  RTS_EVENT_NAMES.service_health_update;
		const isHealthUpdate = (notification_type === eventHealthUpdate);
		if (isHealthUpdate && serviceDisplayId) {
			const typeFields = extraObj.type_fields && JSON.parse(extraObj.type_fields) || {}; 
			const healthChangeValues = typeFields[extraObj.health_field_name];
			let newHealthStatus = healthChangeValues?.[1];

			//TODO: Need to remove once BE change done.
			if (healthChangeValues?.[0] === '*')
				newHealthStatus = newHealthStatus?.[1];

			const isHealthOperational = newHealthStatus === HEALTH_STATUS_ENUM.operational;
			const addServiceToList = (arr, removeArr, id) => {
				const doesServiceIdExist = arr?.includes(id);
				!doesServiceIdExist && arr?.pushObject(id);
				const doesExistToRemove = removeArr?.includes(id);
				doesExistToRemove && removeArr.removeObject(id);
			}
			isHealthOperational 
			? addServiceToList(this.updateServicesToOperational, this.updatedServicesToNeedsAttention, serviceDisplayId)
			: addServiceToList(this.updatedServicesToNeedsAttention, this.updateServicesToOperational, serviceDisplayId);
			sendEvent(this, RTS_EVENT_NAMES.service_health_update);
		}
	}
}

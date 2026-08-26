import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { LIFECYCLE_EVENTS, REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';
import { PAYLOAD_MAPPING_NOTIFICATION } from 'freshservice/constants/ams/integration';
import { convertPayloadLabelKeys } from 'freshservice/utils/ams-utils';

export default class AlertIntegrationPayloadMappingComponent extends Component {
	@reads('args.model') model;
	@reads('args.source') source;
	@tracked isComponentLoading = true;

	reactWidgetComponentMap = REACT_COMPONENTS_MAP.alert.alertPayloadMapping;

	@action
	eventLifecycleCallback(message, port) {
		if (message.action === LIFECYCLE_EVENTS.componentMounted) {
			this.isComponentLoading = false;
			this.args.onReceiveNotification({
				type: PAYLOAD_MAPPING_NOTIFICATION.CONNECT,
				value: port
			});
		}
	}

	@action
	onReceiveNotification(notification) {
		this.args.onReceiveNotification(notification);
	}

	get props() {
		return {
			integrationId: parseInt(this.args.model.id, 10),
			source: this.source.name.toLowerCase(),
			payloadLabels: convertPayloadLabelKeys(this.model.payloadLabels),
			advancedSettings: this.model.advanced_settings,
			payloadMappings: this.model.customPayloadMappings,
			severityMappings: this.model.severityMappings.toJSON(),
			mandatoryFields: this.model.mandatoryFields,
			workspaceId: this.model.workspaceId,
			alertAggregationFields: this.model.alertAggregationFields,
			notify: this.onReceiveNotification,
		};
	}
}

import Component from "@glimmer/component";
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import TimeUtil from 'freshservice/utils/time-util';
import { inject as service } from "@ember/service";
import { A } from '@ember/array';
import { SEVERITY_COLOR_MAP, ALERT_PROPERTY_COMPONENT_MAP } from "freshservice/constants/ams/details";
import {
	ALERT_RESOLVED,
	ALERT_STATES,
	URLS,
	AMS_NAMESPACE
} from "freshservice/constants/ams/common";
import { snakeCaseToCamelCase } from 'freshservice/utils/common';

export default class ModuleAmsDetailsAlertPropertiesComponent extends Component {
	@service intl;
	@service store;
	@service flashMessages;
	@service moment;
	@service fetch;
	@service currentUser;
	@service currentAccount;
	@service workspaces; //Used in template
	@service dateTimeFormats;
	@service agentsGroups;
	@service('services') servicesService;

	@tracked isAssetModalOpen = false;
	@tracked isFieldModalOpen = false;
	@tracked fieldModalContent = null;
	@tracked fieldModalTitle = null;
	@tracked d42BusinessServices = A([]);

	@reads('args.model.assets.length') assetsCount;
	@reads('args.model.assets.firstObject') firstAsset;
	@reads('args.model.customFields') customFields;
	@reads('args.formFields', A([])) formFields;

	excludedAlertProperties = new Set([
		'default_subject',
		'default_description',
		'default_severity',
		'default_state',
		'default_additional_info',
		'default_tags',
		'default_message'
	]);

	get alertState() {
		return this.intl.t(`fs.common.${this.args.model.state}`);
	}

	get isStateDisabled() {
		return (ALERT_RESOLVED === this.args.model.state || !this.currentUser.hasAbility('manage_alerts')) ? 'disabled' : '';
	}
// This was not using any more- Need to check and remove in cleanup
	get status() {
		return this.args.model.state ? this.intl.t(ALERT_STATES[this.args.model.state]) : "-";
	}

	get isMultiWsMode() {
		return this.currentAccount.isMultiWorkspaceMode;
	}

	get severity() {
		return this.args.model
			? SEVERITY_COLOR_MAP[this.args.model.severity]
			: null;
	}

	get acknowledgementInfo() {
		const formattedDate = this.formatDateTime(this.args.model.acknowledgedAt);
		return this.args.model.acknowledgedAt && !this.loadAcknowledgedBy.isRunning
			? this.intl.t("fs.ams.acknowledged_name_date", {name: this.args.model.acknowledgedByName, date: formattedDate})
			: null;
	}

	get openReopenText(){
		return this.intl.t("fs.common.open");
	}

	get isAlertArchived() {
		return this.args.model.archived;
	}

	get isCustomAlertFieldsEnabled() {
		return this.currentAccount.hasTempFeature('itom_alert_custom_fields');
	}

	get impactedServicesCount() {
		return this.impactedServices.length;
	}

	get impactedServices() {
		return this.currentAccount.isD42Enabled ? this.d42BusinessServices : this.args.model.assets;
	}
	
	get impactedServicesTitleKey() {
		return this.currentAccount.isD42Enabled
			? 'fs.services.list_impacted_business_services'
			: 'fs.services.list_impacted_services';
	}

	get impactedServicesSubTitleKey() {
		return this.currentAccount.isD42Enabled
			? 'fs.services.list_impacted_business_services_sub_title'
			: 'fs.services.list_impacyed_services_sub_title';
	}

	get resourceLabelKey() {
		return this.currentAccount.isD42Enabled ? "fs.common.placeholder.modules.alert.alert_resource" : "fs.ams.attrs.resource";
	}

	get impactedServiceLabelKey() {
		return this.currentAccount.isD42Enabled ? "fs.ams.attrs.impacted_service_asset" : "fs.ams.attrs.impacted_service";
	}

	get alertDisplayFields() {
		let fields = this.formFields.reduce((acc, field) => {
			const fieldType = field.fieldType;
			if (!this.excludedAlertProperties.has(fieldType) && !field.deleted) {
				const fieldValue = field.custom
					? this.args.model.customFields[field.name]
					: this.args.model[snakeCaseToCamelCase(field.name)];
				const content = this.transformCustomFieldContent(fieldType, fieldValue);
				const componentName =
					ALERT_PROPERTY_COMPONENT_MAP[fieldType] ||
					ALERT_PROPERTY_COMPONENT_MAP.default;
				acc.push({
					label: field.name === 'resource' 
						? this.intl.t(this.resourceLabelKey)
						: field.label,
					name: field.name,
					content,
					fieldType,
					componentName,
					custom: field.custom,
				});
			}
			return acc;
		}, []);

		const defaultTagsField = this.formFields.find(
			(f) => f.fieldType === 'default_tags'
		);
		if (defaultTagsField) {
			fields.push({
				label: defaultTagsField.label,
				name: defaultTagsField.name,
				content: this.args.model[defaultTagsField.name],
				fieldType: defaultTagsField.fieldType,
				componentName: ALERT_PROPERTY_COMPONENT_MAP[defaultTagsField.fieldType]
			});
		}
		return fields;
	}

	constructor(){
		super(...arguments);
		this.loadAcknowledgedBy.perform();
		this.getFirstServiceDetails.perform();
	}

	@(task(function* () {
		if (this.currentAccount.isD42Enabled) {
			// D42: Fetch business services using business_service_ids from alert
			const businessServiceIds = this.args.model.businessServiceIdArray;
			if (businessServiceIds.length) {
				const services = yield this.servicesService.getD42BusinessServiceDetails.perform(businessServiceIds.join(','));
				this.d42BusinessServices = A(services);
			}
		} else {
			// Non-D42: Use existing flow
			if(!this.firstAsset.name) {
				yield this.servicesService.getServiceWithIds.perform([this.args.model.id], {
					module_name: AMS_NAMESPACE,
					reqType: 'associations',
					forList: this.isAlertArchived ? 'archived_alerts' : 'alerts',
					primary: true
				});
			}
		}
	}).drop()) getFirstServiceDetails;

	@(task(function*() {
		if(this.args.model.acknowledgedBy != null) {
			let agent = this.agentsGroups.getAgent(this.args.model.acknowledgedBy);

			if(agent) {
				set(this.args.model, 'acknowledgedByName', agent.displayName);
			}
			else {
				const isUserRecordExist = this.store.hasRecordForId('user', this.args.model.acknowledgedBy);
				if(!isUserRecordExist) {
					yield this.agentsGroups.getForgottenUsers.perform([this.args.model.acknowledgedBy]);
				}
				set(this.args.model, 'acknowledgedByName',this.store.peekRecord('user', this.args.model.acknowledgedBy).displayName);
			}
		}
	}).drop()) loadAcknowledgedBy;

	formatDateTime(time) {
		const format = this.dateTimeFormats.getFormat['fullDateTimeAt']
		return TimeUtil.formatDate(time, format, this.moment)
	}

	transformCustomFieldContent(fieldType, value) {
		if (fieldType === 'custom_date_time' || fieldType === 'default_occurrence_time') {
			return value ? this.formatDateTime(value) : '-';
		}
		return value;
	}

	@action
	async resolveAlert(dropdown) {
		let params = { alerts: { ids: [+this.args.model.id] }, update_field: 'state' };
		let successMsg = this.intl.t("fs.ams.bulk_actions.success.resolve_alert_detail");
		let failureMsg = this.intl.t("fs.errors.something_went_wrong");
		let response = await this.fetch
			.request(URLS.ALERT_BULK_ACTION, { method: "PUT", body: params })
			.catch(() => this.flashMessages.danger(failureMsg));

		if (response) {
			dropdown.actions.close();
			this.args.model.reload();
			this.flashMessages.success(successMsg);
		}
	}

	@action
	openCustomFieldModal(field) {
		this.isFieldModalOpen = true;
		this.fieldModalContent = field.content;
		this.fieldModalTitle = field.label;
	}

	@action
	onShowMoreAssets() {
		this.isAssetModalOpen = true;
	}
}

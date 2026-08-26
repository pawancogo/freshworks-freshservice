import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { camelize } from '@ember/string';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { schedule } from '@ember/runloop';
import {
	MONITORING_TOOLS_EDIT_FORM,
	EMAIL_MON_TOOL_FIELDS_MAP,
	ACCORDION_RENDER_COMPONENT,
	ALERT_AGGREGATION_FORM_FIELDS,
	ALERT_AGGREGATION_FORM_FIELDS_D42
} from 'freshservice/constants/ams/monitoring-tools/form';
import { FIELD_MAPPING_VALIDATIONS, PAYLOAD_MAPPING_NOTIFICATION } from 'freshservice/constants/ams/integration';

import { LINKS } from 'freshservice/constants/ams/monitoring-tools/support-links';

export default class AdminItomAlertIntegrationEditForm extends Component {
	supportLink = LINKS.EMAIL_PAYLOAD_MAPPING;
	formSchema = MONITORING_TOOLS_EDIT_FORM;
	emailMonToolFieldsMap = EMAIL_MON_TOOL_FIELDS_MAP;
	accordionRenderComponent = ACCORDION_RENDER_COMPONENT;

	@service intl;
	@service router;
	@service flashMessages;
	@service currentAccount;

	@tracked isAllExpanded = false;
	@tracked showErrors = false;
	@tracked isCustomPayloadMappingDirty = false;

	get disableAggregationFields() {
		return this.args.model.alertAggregationFields.length >= FIELD_MAPPING_VALIDATIONS.ALERT_AGGREGATION_FIELDS.MAX;
	}

	constructor() {
		super(...arguments);
		if (!this.isCustomAlertFieldsEnabled) {
			this.buildFormFields();
		}
	}

	get isCustomAlertFieldsEnabled() {
		return this.currentAccount.hasTempFeature('itom_alert_custom_fields');
	}

	@(task(function* (model) {
		const { validations } = yield model.validate();
		this.showErrors = true;
		if (validations.isValid && model.hasDirtyAttributes) {
			yield model.save({
				adapterOptions: {
					isEmail: !!this.args.model.email,
					isNewEmail: true
				}
			})
				.then(this.onSuccess.bind(this))
				.catch(this.onFailure.bind(this));
		}
		else {
			schedule('afterRender', () => {
				document.querySelector(".monitoring-tools-edit-form .render-component > .has-error").scrollIntoView({block: "start"});
			});
		}
	}).drop()) saveModel;

	@action
	onRequestSave() {
		this.args.port.postMessage({
			action: 'itom',
			payload: { type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_VALIDATION_STATUS },
		});
	}

	@(task(function* () {
		yield this.args.model.save({
			adapterOptions: {
				isEmail: !!this.args.model.email,
				isNewEmail: true
			}
		})
			.then(this.onSuccess.bind(this))
			.catch(this.onFailure.bind(this));
	}).drop()) confirmSave;

	onSuccess() {
		const serviceId = this.router.currentRoute.queryParams?.service_id;
		this.flashMessages.success(this.intl.t('fs.ams.admin.alert_integration.status_texts.update_success'));
		if(serviceId) {
			this.args.navigateToServiceDetails(serviceId);
		}
		else {
			this.args.navigateToIntegrationsList();
		}
	}

	onFailure() {
		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'))
	}

	buildFormFields() {
		if (this.args.model.email) {
			const renderComponentFields = Object.keys(this.emailMonToolFieldsMap).map((mapFieldName) => {
				const accordionRenderCompField = this.accordionRenderComponent(mapFieldName);
				accordionRenderCompField.fieldOptions.accordion = {
					isExpanded: mapFieldName === 'message',
					onToggle: this.onToggleAccordion
				};
				const fieldsSet = this.emailMonToolFieldsMap[mapFieldName];
				const mappingFields = fieldsSet.reduce((acc, fieldsFn) => {
					const fieldClass = `payloadMappingsNew.${ camelize(mapFieldName)}`;
					const fields = typeof fieldsFn === 'function' ? fieldsFn(fieldClass, this.intl) : fieldsFn;
					return [...acc, ...fields];
				}, []);
				accordionRenderCompField.fields = mappingFields;
				return accordionRenderCompField;
			});
			const aggregationFieldsFn = this.currentAccount.isD42Enabled 
				? ALERT_AGGREGATION_FORM_FIELDS_D42 
				: ALERT_AGGREGATION_FORM_FIELDS;
			const aggregationFields = aggregationFieldsFn(this.intl);
			set(this.formSchema, 'fields', [ ...renderComponentFields, ...aggregationFields]);
		}
	}

	@action
	onClose() {
		this.router.transitionTo('admin.itom.alert-integrations');
	}

	@action
	onToggleAllAccordion() {
		const newFlag = !this.isAllExpanded;
		this.formSchema.fields.forEach(field => {
			if(field.fieldOptions?.accordion) {
				set(field.fieldOptions.accordion, 'isExpanded', newFlag);
			}
		});
		this.isAllExpanded = newFlag;
	}

	@action
	onToggleAccordion(field, $ele) {
		const $header = $ele.querySelector?.('.ui-accordion-header-trigger');
		if($header && $header.ariaExpanded !== String(field.fieldOptions.accordion.isExpanded)) {
			$header.click();
		}
	}

	@action
	openAdvanceSettings(e) {
		if(e.target.nodeName === 'a') {
			// Need to open the advance settings
		}
		set(this.args.advanceSettingsState, 'isAdvancedSettingsOpen', true);
	}

	@action
	addAdvanceSettingsElement() {
		const preSelectedElementForAdvSettings = document.querySelector('.monitoring-tools-edit-form .render-component .tags');
		if(preSelectedElementForAdvSettings) {
			const advanceSettingsElement =  `<p class="reopen-helper" role="button">${this.intl.t('fs.ams.admin.mtool.edit.reopen_helper')}</p>`
			preSelectedElementForAdvSettings.insertAdjacentHTML("afterend", advanceSettingsElement);
			document.querySelector('.monitoring-tools-edit-form .render-component .reopen-helper .btn-link').addEventListener('click', this.openAdvanceSettings);
		}
	}

	@action
	onReceiveNotification(notification) {
		switch (notification.type) {
			case PAYLOAD_MAPPING_NOTIFICATION.CONNECT:
				this.args.onReceivePort(notification.value);
				break;
			case PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_DIRTY:
				set(this, 'isCustomPayloadMappingDirty', notification.value.isDirty);
				break;
			case PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_VALIDATION_STATUS:
				if (notification.value.isValid) {
					set(this.args.model, 'customPayloadMappings', notification.value.payloadMappings);
					set(this.args.model, 'severityMappings', notification.value.severityMappings);
					set(this.args.model, 'alertAggregationFields', notification.value.alertAggregationFields);
					this.confirmSave.perform();
				}
				break;
			case PAYLOAD_MAPPING_NOTIFICATION.OPEN_ADVANCED_SETTINGS:
				set(this.args.advanceSettingsState, 'isAdvancedSettingsOpen', true);
				break;
			default:
				break;
		}
	}
}

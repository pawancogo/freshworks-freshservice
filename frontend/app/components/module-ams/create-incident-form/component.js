import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { schedule } from '@ember/runloop';
import { isArray, A } from '@ember/array';
import { set } from '@ember/object';
import { alias } from 'macro-decorators';
import translatePaths from 'freshservice/utils/translate-path-value';
import {
	ALERT_SEVERITY_VS_INC_PRIORITY_MAP,
	NEW_INCIDENT_FORM_SCHEMA,
	ALERT_FORM_FIELD_TYPES,
} from 'freshservice/constants/ams/details';
import TimeUtil from 'freshservice/utils/time-util';
import htmlEscape from 'freshservice/utils/html-escape';
import { htmlSafe } from '@ember/template';
import { getDataFromAlert } from 'freshservice/utils/modules/ams/alert';
import { INCIDENT_TYPES } from 'freshservice/constants/ams/common';
import { snakeCaseToCamelCase } from 'freshservice/utils/common';

export default class ModuleAmsCreateIncidentFormComponent extends Component {
	@service store;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service intl;
	@service fetch;
	@service modal;
	@service dateTimeFormats;
	@service moment;
	@service('ticket-field') ticketFieldsService;
	@service('alerts') alertService;
	@service('module-fields') moduleFields;
	@service agentsGroups;

	@tracked modelSchema = null;
	@tracked descriptionDetails = A([]);
	@tracked statusFields;
	@tracked priorityFields;
	@tracked alertFormFields = null;

	@alias('saveAction.isRunning') isSaveInProgress;

	formSchema = null;
	currentLocale;

	constructor() {
		super(...arguments);
		this.currentLocale =
			this.currentUser.language || this.currentAccount.language || 'en';

		if (this.isDetachAlertFlagEnabled && !this.isMultiAlertArray) {
			this.fetchAlertFormFields.perform();
		}

		this.loadTicketFields.perform();
	}

	get isDetachAlertFlagEnabled() {
		return this.currentAccount.hasTempFeature('itom_dis_alert_inc');
	}

	get isMultiAlertArray() {
		return isArray(this.args.model) && this.args.model.length > 1;
	}

	get formRenderState() {
		const isLoading =
			this.isDetachAlertFlagEnabled &&
			!this.isMultiAlertArray &&
			this.fetchAlertFormFields.isRunning;

		const shouldRender =
			!this.isDetachAlertFlagEnabled ||
			this.isMultiAlertArray ||
			!!this.alertFormFields;

		return {
			isLoading,
			shouldRender,
		};
	}

	get incidentType() {
		return getDataFromAlert(this.args.model, 'incidentType');
	}

	get submitBtnText() {
		let state = this.isSaveInProgress ? 'associating' : 'associate';
		return this.intl.t(`fs.ams.bulk_actions.${state}`);
	}
	get selectedAlertsWorkSpaceId() {
		return isArray(this.args.model)
			? this.args.model.firstObject?.get('workspaceId')
			: this.args.model.get('workspaceId');
	}

	get groupChoices() {
		let groupChoicesList = [];
		if (this.currentAccount.isMultiWorkspaceMode) {
			groupChoicesList = this.agentsGroups.getGroupObjectsByWorkspace(
				this.selectedAlertsWorkSpaceId
			);
		} else {
			groupChoicesList = this.agentsGroups.groups;
		}
		return groupChoicesList
			.map(({ id, name }) => ({ id, label: name }))
			.toArray();
	}

	get fieldTypeFormatters() {
		return {
			[ALERT_FORM_FIELD_TYPES.DATE_TIME]: (value) => {
				const format = this.dateTimeFormats.getFormat['dateTimeWithoutYearAt'];
				return TimeUtil.formatDate(value, format, this.moment);
			},
			[ALERT_FORM_FIELD_TYPES.URL]: (value) => {
				const escapedValue = htmlEscape(value);
				return `<a title=${escapedValue} href=${escapedValue} target='_blank' rel='noopener noreferrer'>
						${escapedValue}
					</a>`;
			},
		};
	}

	get valueTypeFormatters() {
		return [
			{
				check: (value) => value === null || value === undefined,
				format: () => '-',
			},
			{
				check: (value) => Array.isArray(value),
				format: (value) => htmlEscape(value.join(', ')),
			},
			{
				check: (value) => typeof value === 'object',
				format: (value) => htmlEscape(JSON.stringify(value)),
			},
		];
	}

	get fieldFilterConfig() {
		return {
			excludedFields: new Set(['description', 'occurrence_time']),
			alwaysVisibleFields: new Set(['tags', 'additional_info']),
			endFields: ['tags', 'additional_info'],
			fieldMapping: {
				message: 'subject'
			}
		};
	}


	/**
	 * Gets the value of a field from the alert model
	 * Handles both default fields and custom fields
	 * Uses fieldMapping config for special field mappings
	 */
	getFieldValue(fieldName, isCustom) {
		if (isCustom) {
			const customFields = this.getModelAttr('customFields');
			return customFields ? customFields[fieldName] : null;
		}

		const mappedFieldName = this.fieldFilterConfig.fieldMapping[fieldName];
		if (mappedFieldName) {
			return this.getModelAttr(mappedFieldName);
		}

		const camelCaseName = snakeCaseToCamelCase(fieldName);
		return this.getModelAttr(camelCaseName);
	}

	/**
	 * Formats a value for display in the table
	 * Uses strategy pattern for extensible formatting logic
	 * @param {*} value - The value to format
	 * @param {Number} fieldType - The field type identifier
	 * @returns {String} Formatted value as HTML-safe string
	 */
	formatFieldValue(value, fieldType) {
		const fieldTypeFormatter = this.fieldTypeFormatters[fieldType];
		if (fieldTypeFormatter && value !== null && value !== undefined) {
			return fieldTypeFormatter(value);
		}

		for (const formatter of this.valueTypeFormatters) {
			if (formatter.check(value)) {
				return formatter.format(value);
			}
		}

		return htmlEscape(String(value));
	}

	/**
	 * Generates the additional info section as a nested table
	 * @param {Object} additionalInfo - The additional info object to render
	 * @param {String} label - The label for the additional info section (default: 'Additional Info')
	 * @returns {String} HTML string for the additional info table row, or empty string if no data
	 */
	generateAdditionalInfo(additionalInfo, label = 'Additional Info') {
		if (
			!additionalInfo ||
			typeof additionalInfo !== 'object' ||
			!Object.keys(additionalInfo).length
		) {
			return '';
		}

		let nestedRows = '';
		for (const key in additionalInfo) {
			nestedRows += `<tr>
					<td class='alert-incident-info-key'>${htmlEscape(key)}</td>
				<td class='alert-incident-info-value'>${htmlEscape(
					String(additionalInfo[key])
				)}</td>
				</tr>`;
		}

		return `<tr>
			<td class='alert-incident-info-key'>${htmlEscape(label)}</td>
			<td>
				<table class='additional-info'>
					<tbody>
						${nestedRows}
					</tbody>
									</table>
								</td>
							</tr>`;
	}

	translateFormSchema() {
		translatePaths(NEW_INCIDENT_FORM_SCHEMA, this.intl);
		set(this, 'formSchema', NEW_INCIDENT_FORM_SCHEMA);
	}

	getModelAttr(attr) {
		let modelAttr;
		if (isArray(this.args.model))
			modelAttr =
				this.args.model.length === 1
					? this.args.model.firstObject.get(attr)
					: '';
		else modelAttr = this.args.model.get(attr);
		return modelAttr;
	}

	getTicketFieldChoice(choices) {
		return choices.map(({ id, value }) => ({
			id: id.toString(),
			label: value,
		}));
	}

	/**
	 * Alert 'severity' to Incident 'priority' Auto Mapper
	 *
	 * Returns the possible incident priority value (or highest priority value)
	 * mapped based on the selected alert (or alerts) 'severity' value.
	 *
	 * ['ok']																	--> 1 (low)
	 * ['ok', 'warning']											--> 2 (medium)
	 * ['ok', 'warning', 'error']							--> 3 (high)
	 * ['ok', 'warning', 'error', 'critical']	--> 4 (urgent)
	 *
	 * @returns {number}
	 */

	getMappedIncidentPriority() {
		const MAP = ALERT_SEVERITY_VS_INC_PRIORITY_MAP;

		let maxPriority = () => {
			let mappedPriorities = this.args.model.map(
				(alert) => MAP[alert.get('severity')]
			);
			return Math.max(...mappedPriorities);
		};

		let priority = this.isMultiAlertArray
			? maxPriority()
			: MAP[this.getModelAttr('severity')];

		return priority;
	}

	get resourceLabelKey() {
		return this.currentAccount.isD42Enabled ? "fs.common.placeholder.modules.alert.alert_resource" : "fs.ams.attrs.resource";
	}

	/**
	 * Generates the alert info table with hardcoded fields
	 * Remove after isDetachAlertFlagEnabled is cleaned up
	 */
	generateAlertInfoTableLegacy() {
		let format = this.dateTimeFormats.getFormat['dateTimeWithoutYearAt'];
		let formattedOccurrenceTime = TimeUtil.formatDate(
			this.getModelAttr('occurrenceTime'),
			format,
			this.moment
		);
		const additionalInfo = this.getModelAttr('additionalInfo');
		const additionalInfoHtml = this.generateAdditionalInfo(additionalInfo);

		return `<div id='alert_incident_info'>
			<div>${htmlSafe(this.getModelAttr('description'))}</div>
					<table>
						<tbody>
							<tr>
								<td class='alert-incident-info-key'>Created Time</td>
								<td class='alert-incident-info-value format-date'>${formattedOccurrenceTime}</td>
							</tr>
							<tr>
								<td class='alert-incident-info-key'>Integration Name</td>
						<td class='alert-incident-info-value'>${htmlEscape(
							this.getModelAttr('integrationName')
						)}</td>
							</tr>
							<tr>
								<td class='alert-incident-info-key'>Node</td>
						<td class='alert-incident-info-value'>${htmlEscape(
							this.getModelAttr('node')
						)}</td>
							</tr>
							<tr>
								<td class='alert-incident-info-key'>Metric Name</td>
						<td class='alert-incident-info-value'>${htmlEscape(
							this.getModelAttr('metricName')
						)}</td>
							</tr>
							<tr>
								<td class='alert-incident-info-key'>Metric Value</td>
						<td class='alert-incident-info-value'>${htmlEscape(
							this.getModelAttr('metric_value') || '-'
						)}</td>
							</tr>
							<tr>
								<td class='alert-incident-info-key'>${this.intl.t(this.resourceLabelKey)}</td>
								<td class='alert-incident-info-value'>${htmlEscape(this.getModelAttr('resource'))}</td>
							</tr>
							<tr>
								<td class='alert-incident-info-key'>Alert Tags</td>
						<td class='alert-incident-info-value'>${htmlEscape(
							this.getModelAttr('tags')
						)}</td>
					</tr>
					${additionalInfoHtml}
				</tbody>
			</table>
		</div>`;
	}

	/**
	 * Determines if a field should be included in the alert info table
	 * @param {Object} field - The field to check
	 * @returns {boolean} Whether the field should be included
	 */
	shouldIncludeField(field) {
		const fieldName = field.get('name');
		const config = this.fieldFilterConfig;

		if (config.excludedFields.has(fieldName) || field.get('deleted')) {
			return false;
		}

		if (config.alwaysVisibleFields.has(fieldName)) {
			return true;
		}

		return field.get('visible');
	}

	/**
	 * Organizes fields for the alert info table by filtering, separating, and ordering
	 * @param {Array} fields - Array of alert form fields
	 * @returns {Object} { regularFields, endFields }
	 */
	organizeFields(fields) {
		const config = this.fieldFilterConfig;
		const regularFields = [];
		const endFieldsMap = new Map();

		fields.forEach((field) => {
			if (!this.shouldIncludeField(field)) {
				return;
			}

			const fieldName = field.get('name');

			if (config.endFields.includes(fieldName)) {
				endFieldsMap.set(fieldName, field);
			} else {
				regularFields.push(field);
			}
		});

		const orderedEndFields = config.endFields
			.map(name => endFieldsMap.get(name))
			.filter(Boolean);

		return {
			regularFields,
			endFields: orderedEndFields
		};
	}

	/**
	 * Generates the alert info table dynamically based on alertFormFields
	 */
	generateAlertInfoTable() {
		if (!this.alertFormFields || !this.alertFormFields.length) {
			return '';
		}

		const { regularFields, endFields } = this.organizeFields(this.alertFormFields);
		const orderedFields = [...regularFields, ...endFields];

		// Generate table rows
		let tableRows = '';
		orderedFields.forEach((field) => {
			const fieldName = field.get('name');
			const fieldLabel = field.get('label');
			const fieldType = field.get('type');
			const isCustom = field.get('custom');

			const value = this.getFieldValue(fieldName, isCustom);

			if (fieldName === 'additional_info') {
				const additionalInfoRow = this.generateAdditionalInfo(
					value,
					fieldLabel
				);
				if (additionalInfoRow) {
					tableRows += additionalInfoRow;
				}
			} else {
				let formattedValue = this.formatFieldValue(value, fieldType);
				const infoValueClass =
					fieldType === ALERT_FORM_FIELD_TYPES.DATE_TIME ? ' format-date' : '';

				tableRows += `<tr>
					<td class='alert-incident-info-key'>${htmlEscape(fieldLabel)}</td>
					<td class='alert-incident-info-value ${infoValueClass}'>${formattedValue}</td>
				</tr>`;
			}
		});
		let format = this.dateTimeFormats.getFormat['dateTimeWithoutYearAt'];
		let formattedOccurrenceTime = TimeUtil.formatDate(
			this.getModelAttr('occurrenceTime'),
			format,
			this.moment
		);
		return `<div id='alert_incident_info'>
			<div>${htmlSafe(this.getModelAttr('description'))}</div>
			<table>
				<tbody>
					<tr>
						<td class='alert-incident-info-key'>Created Time</td>
						<td class='alert-incident-info-value format-date'>${formattedOccurrenceTime}</td>
					</tr>
					<tr>
						<td class='alert-incident-info-key'>Integration Name</td>
						<td class='alert-incident-info-value'>${htmlEscape(
							this.getModelAttr('integrationName')
						)}</td>
							</tr>
					${tableRows}
						</tbody>
					</table>
		</div>`;
	}

	prepareModelSchema() {
		let selectedAlerts = isArray(this.args.model)
			? this.args.model.map((alert) => alert.get('id'))
			: [this.args.model.get('id')];

		// Setup modalSchema with defaults
		const generatedAlertInfoTable = this.isDetachAlertFlagEnabled
			? this.generateAlertInfoTable()
			: this.generateAlertInfoTableLegacy();

		this.descriptionDetails =
			isArray(this.args.model) && this.args.model.length >= 1
				? ''
				: generatedAlertInfoTable;
		let ticketAttributes = {
			subject: this.getModelAttr('subject'),
			// desciption will be available in detail page but not in list page
			// to be consistent with list page commenting this out
			description:
				this.descriptionDetails || htmlEscape(this.getModelAttr('description')),
			priority: this.getMappedIncidentPriority(),
			requesterId: this.currentUser.get('userId'),
			alertIds: selectedAlerts,
			workspaceId: this.selectedAlertsWorkSpaceId,
		};
		let ticketSchema = this.store.createRecord('alertTicket', ticketAttributes);

		this.setChoicesForFormFieldSchema({
			attr: 'priority',
			label: this.priorityField.label,
			choices: this.getTicketFieldChoice(this.priorityField.choices),
		});
		this.setChoicesForFormFieldSchema({
			attr: 'groupId',
			label: 'Group',
			choices: this.groupChoices,
		});
		// populate options passed from parent
		this.setChoicesForFormFieldSchema({
			attr: 'status',
			label: this.statusField.label,
			choices: this.getTicketFieldChoice(this.statusField.choices),
		});
		schedule('afterRender', () => {
			let subjectFieldSelector = "input[name='alert-ticket[subject]']";
			let subjectField = document.querySelector(subjectFieldSelector);
			subjectField && subjectField.focus();
		});
		this.modelSchema = ticketSchema;
	}

	// Set Group list in the form schema choices for 'Assign to' dropdown
	setChoicesForFormFieldSchema({ attr, label, choices }) {
		this.formSchema.fields.forEach((field) => {
			if (
				(attr === 'status' && field.name === 'status') ||
				(attr === 'priority' && field.name === 'priority') ||
				(attr === 'groupId' && field.name === 'groupId')
			) {
				set(field, 'label', label);
				set(field, 'getChoices', choices);
			}
		});
	}

	@(task(function* () {
		this.priorityField = yield this.ticketFieldsService.getField('priority');
		this.statusField = yield this.ticketFieldsService.getField('status');
		yield this.agentsGroups.taskInstance;

		if (this.isDetachAlertFlagEnabled && !this.isMultiAlertArray) {
			yield this.fetchAlertFormFields.last;
		}

		this.translateFormSchema();
		this.prepareModelSchema();
	})
		.drop()
		.cancelOn('deactivate'))
	loadTicketFields;

	@(task(function* () {
		yield this.moduleFields.fetchModuleFields.perform(
			'alert',
			null,
			this.selectedAlertsWorkSpaceId,
			{
				moduleFieldsUrlPrefix: 'ams',
				moduleFieldsUrlPath: 'alert-form-fields',
				moduleFieldsPayloadKey: 'alert_form_fields',
			}
		);
		this.alertFormFields = this.store.peekAll('alert-form-field');
	}).drop())
	fetchAlertFormFields;

	@(task(function* (modelSchema) {
		let { validations } = yield modelSchema.validate();
		let errorMsg = this.intl.t('fs.errors.something_went_wrong');
		if (this.alertService.isMIMImpactsEnabled) {
			const incidentType = this.incidentType.toUpperCase();
			set(modelSchema, 'ticketType', INCIDENT_TYPES[incidentType].value);
		}
		// Validate
		if (validations.isValid && modelSchema.hasDirtyAttributes) {
			// 'hasErrors' to be set explicitly, if individual fields used from ember form add-on
			modelSchema.hasErrors = false;

			// Model save
			yield modelSchema
				.save()
				.then((response) => {
					this.args.onSubmit({
						operation: `new_${this.incidentType}`,
						values: { displayId: response.displayId, refId: response.id },
					});
				})
				.catch(() => {
					this.flashMessages.danger(errorMsg);
				}) // throw error in ui, skip callback
				.finally(() => {
					this.state = null;
				});
		} else {
			// Validation failed
			modelSchema.hasErrors = true;
		}
	})
		.drop()
		.cancelOn('deactivate'))
	saveAction;

	willDestroy() {
		super.willDestroy(...arguments);
		this.modelSchema.rollbackAttributes();
	}
}

import Component from '@glimmer/component';
import Table from 'ember-light-table';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { LOG_CELL_COMPONENTS_MAP, LOG_DEFAULT_CELL_COMPONENT } from 'freshservice/constants/ams/details';
import { snakeCaseToCamelCase } from 'freshservice/utils/common';
import { CUSTOM_SOURCE_NAMES } from 'freshservice/constants/ams/integration';

export default class Details extends Component {
	@service intl;
	@service('alert-logs') alertLogsService;
	@service store;
	@service currentAccount;

	@reads('args.headers') headers;

	get resourceLabelKey() {
		return this.currentAccount.isD42Enabled ? "fs.common.placeholder.modules.alert.alert_resource" : "fs.ams.attrs.resource";
	}

	get table() {
		return Table.create({
			columns: this.columns,
			rows: this.args.logs
		});
	}

	get isEmailAlert() {
		return this.args.alert.channel === CUSTOM_SOURCE_NAMES.email.toLowerCase();
	}

	getColumnLabel(header) {
		if (header.name === 'resource') {
			return this.intl.t(this.resourceLabelKey);
		}
		return header.default ? this.intl.t(`fs.ams.details.${header.name}`) : header.label;
	}

	get columns() {
		const isAlertLogPayloadEnabled = this.currentAccount.hasTempFeature('itom_alert_log_payload');
		return this.headers.reduce((columns, header) => {
			if (header.name === 'display_id' || ((!isAlertLogPayloadEnabled || this.isEmailAlert) && header.name === 'payload')) {
				return columns;
			}

			let cellComponent = LOG_CELL_COMPONENTS_MAP[header.field_type] || LOG_DEFAULT_CELL_COMPONENT;
			const isDateHeader = header.field_type === 'custom_date_time' || header.name === 'occurrence_time';

			if (header.default) {
				cellComponent = LOG_CELL_COMPONENTS_MAP[header.name] || LOG_DEFAULT_CELL_COMPONENT;
			} else if (isDateHeader) {
				cellComponent = LOG_CELL_COMPONENTS_MAP[header.field_type];
			}

			const valuePath = header.key.replace(/^custom_fields\./, '');

			columns.push({
				label: this.getColumnLabel(header),
				valuePath: header.default ? snakeCaseToCamelCase(valuePath) : `customFields.${valuePath}`,
				hidden: !header.selected,
				sortable: false,
				cellComponent,
				classNames: `cell-alert-${header.name}-header ${isDateHeader ? 'cell-date-type' : ''}`,
				cellClassNames: `cell-alert-${header.name}-item ${isDateHeader ? 'cell-date-type' : ''}`,
				canDisable: !header.fixed
			});

			return columns;
    }, []);
	}

	/**
	 * Updates the 'selected' property of each header based on the provided columns object.
	 * Used to reflect user column selection in the UI.
	 */
	updateHeaderSelection(cols) {
		this.headers.forEach(header => {
			const key = header.key;
			let camelKey = snakeCaseToCamelCase(key);
			const isCustomField = key.startsWith('custom_fields.');
			if (isCustomField) {
				const customFieldName = key.replace(/^custom_fields\./, '');
				camelKey = `customFields.${customFieldName}`;
			}
			header.selected = !cols[camelKey];
    });
	}

	/**
	 * Builds the payload for saving column preferences, including selected and frozen columns.
	 * Used when persisting user column configuration.
	 */
	buildColumnPreferencePayload(headers, sourceId) {
		const payload = {
			columns : {},
			frozen_columns: [],
			workspace_id: this.args.alert.workspaceId,
			source_id: sourceId
		};

		headers.forEach(header => {
			if(header.selected) {
				payload.columns[header.name] = header.position;
			}
			if(header.frozen) {
				payload.frozen_columns.push(header.name);
			}
		});
		return payload;
	}

	/**
	 * Saves the user's column preferences for the alert log table.
	 * Triggers the service to persist the configuration.
	 */
	@action
	saveColumnPreference(cols, isAllSources = false) {
		this.updateHeaderSelection(cols);
		const sourceId = isAllSources ? null : this.args.alert.sourceId;
		const payload = this.buildColumnPreferencePayload(this.headers, sourceId);
		this.alertLogsService.saveTableColumnsPreference.perform(payload, this.headers).then((updatedHeaders) => {
			this.args.onUpdateAlertLogHeaders(updatedHeaders);
		});
	}

	/**
	 * Saves the user's column preferences for the alert log table for all sources.
	 * Triggers the service to persist the configuration.
	 */
	@action
	saveColumnPreferenceForAllSources(cols) {
		this.saveColumnPreference(cols, true);
	}
}

import Model from '@ember-data/model';
import Service, { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { ALERT_LOG_CONFIG } from 'freshservice/constants/alerts/log/table-config';
import { transformHeaderToAPIFormat } from 'freshservice/utils/tcpr/common';

export default class AlertLogService extends Service {
	@service store;
	@service flashMessages;
	@service intl;
	@service requestHeader;
	@service fetch;

	/**
	 * Updates the alert log table headers in the Ember Data store.
	 * Transforms each header to API format and sets the id property.
	 * Update the position property if it exists, otherwise increments the position.
	 * @param {Array} headers - Array of header objects to update in the store.
	 */
	updateAlertLogHeaders(headers) {
		let position = 1;
		const allHeaders = headers.map((header) => {
			if (header instanceof Model) {
				header = transformHeaderToAPIFormat(header);
			}
			header.id = header.name;
			if (header.position) {
				position = header.position;
			} else {
				header.position = ++position;
			}
			return header;
		});

		this.store.pushPayload('alertLogTableHeader', {
			'alert-log-table-header': allHeaders,
		});

		return allHeaders;
	}

	/**
	 * Fetches alert log table headers for a given workspace and source.
	 *
	 * @param {number} workspaceId - The workspace ID for which to fetch headers.
	 * @param {number} sourceId - The source ID for which to fetch headers.
	 * @yields {Array} - The fetched headers.
	 */
	@(task(function* (workspaceId, sourceId) {
		let headers = [];
		const queryParams = {
			workspace_id: workspaceId,
			source_id: sourceId,
		};

		try {
			headers = yield this.store.query(
				ALERT_LOG_CONFIG.moduleTableHeader,
				queryParams
			);
			return this.updateAlertLogHeaders(headers.toArray());
		} catch {
			this.flashMessages.danger(
				this.intl.t('fs.tcpr_common.failure.table_headers_fetch')
			);
			return null;
		}
	}).drop())
	fetchHeaders;

	/**
	 * Saves the user's column preferences for the alert log table.
	 * Sends a PUT request to persist the preferences and updates the store on success.
	 * @param {Object} payload - The payload containing column preferences to save.
	 * @param {Object} headersModel - Model containing the headers
	 * @yields {void}
	 */
	@(task(function* (payload, headers) {
		const alertLogHeaders = this.store.peekAll('alert-log-table-header');
		try {
			const result = yield alertLogHeaders.firstObject.saveColPreference(payload);
			const updatedHeaders = this.updateAlertLogHeaders(result.headers);
			this.flashMessages.success(this.intl.t('fs.common.column_customizer.updated'));
			return updatedHeaders;
		} catch (e) {
			this.flashMessages.danger(
				this.intl.t('fs.errors.something_went_wrong')
			);
			return headers;
		}
	}).drop())
	saveTableColumnsPreference;
}

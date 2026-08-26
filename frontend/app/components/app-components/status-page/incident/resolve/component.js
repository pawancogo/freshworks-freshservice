import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import EmberObject, { set } from '@ember/object';
import { getOwner } from '@ember/application';
import { schedule } from '@ember/runloop';
import moment from 'moment';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';

import {
	helpdeskDateFormats,
	helpdeskTimeFormats,
} from 'freshservice/constants/date-time';
import { getStatusIncidentEndedAtValidations } from 'freshservice/utils/modules/status-page/validations';
import translatePaths from 'freshservice/utils/translate-path-value';
import {
	STATUS_INCIDENT_RESOLVE_FORM_FIELDS,
	RESOLVED_ON_VALIDATION_MESSAGE_KEYS,
} from 'freshservice/constants/common/status-page-incident/incident';

export default class AppComponentsStatusPageIncidentResolveComponent extends Component {
	@reads('args.statusIncident') statusIncident;
	@reads('args.statusPage') statusPage;

	@service store;
	@service dateTimeFormats;
	@service flashMessages;
	@service currentAccount;
	@service intl;

	formSchema;

	@tracked model;

	constructor() {
		super(...arguments);
		this.setIncidentEndedAtWithValidations();
		this.setFormSchema();
		this.addFocusToResolvedOnField();
	}

	get isASMEnabled() {
		return this.currentAccount.hasTempFeature('itom_sp_asm');
	}

	setFormSchema() {
		const formSchema = { ...STATUS_INCIDENT_RESOLVE_FORM_FIELDS };
		const endedAtField = STATUS_INCIDENT_RESOLVE_FORM_FIELDS.fields.find(
			(field) => field.name === 'endedAt'
		);
		set(endedAtField, 'fieldOptions', {
			...endedAtField.fieldOptions,
			dateFormat:
				helpdeskDateFormats[this.dateTimeFormats.currentAccount.dateFormat],
			twentyFourHrFormat:
				helpdeskTimeFormats[this.dateTimeFormats.currentUser.timeFormat],
			maxDate: moment().endOf('day'),
			minDate: moment(this.statusIncident.startedAt).startOf('day'),
		});

		const messageField = formSchema.fields.find(
			(field) => field.name === 'message'
		);
		set(messageField, 'fieldOptions', {
			...messageField.fieldOptions,
			workspaceId: this.statusPage.workspaceId,
			insertCannedResponse: true,
			parseCannedResponsePlaceholders: true,
			canShowCannedResponseBackBtn: true,
			model: { id: this.args.source?.id }, // Passing the ticket id to the canned response component for placeholder parsing
		});

		this.formSchema = translatePaths(formSchema, this.intl);
	}

	/**
	 * addFocusToResolvedOnField - add focus to the resolved on date field
	 */
	addFocusToResolvedOnField() {
		schedule('afterRender', () => {
			document.querySelector('.date-text-field').focus();
		});
	}

	/**
	 * setIncidentEndedAtWithValidations - set the endedAt field with validations
	 */
	setIncidentEndedAtWithValidations() {
		// eslint-disable-next-line ember/no-classic-classes
		this.model = EmberObject.extend({
			endedAt: moment().startOf('minute').toDate(),
			startedAt: this.statusIncident.startedAt,
			statusId: null,
			message: null,
		})
			.reopen(
				getStatusIncidentEndedAtValidations(
					RESOLVED_ON_VALIDATION_MESSAGE_KEYS.RESOLVED_ON_FORM
				)
			)
			.create(
				getOwner(this).ownerInjection(),
				this.isASMEnabled ? { notify_channels: [1] } : {}
			);
	}

	@(task(function* () {
		try {
			let statusList = yield this.statusPage.incidentsUpdateStatuses;
			// Make sure formSchema exists before accessing fields
			const statusFieldConfig = this.formSchema?.fields.find(
				(field) => field.name === 'statusId'
			);
			if (statusFieldConfig) {
				set(statusFieldConfig, 'options', statusList);
			}
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop())
	setIncidentResolveFieldConfig;

	// A separate task for creating and saving the status update model.
	// This encapsulates the logic for creating and saving the status-update record.
	@(task(function* (incident, updateData) {
		const statusUpdateModel = this.store.createRecord(
			'status-update',
			updateData
		);
		yield statusUpdateModel.save({
			adapterOptions: {
				page_id: this.statusPage.id,
				channel_id: this.args.source.id,
				incident_id: incident.id,
				isMaintenanceUpdate: false,
			},
		});
		return statusUpdateModel;
	}).drop())
	saveStatusUpdate;

	// The main task that orchestrates the entire resolution process.
	// It calls the new createStatusUpdate task as a sub-task.
	@(task(function* () {
		try {
			if (this.model.get('validations.isInvalid')) {
				return;
			}
			this.statusIncident.setProperties({
				endedAt: this.model.endedAt,
				status: 2,
				...(this.isASMEnabled
					? { notify_channels: this.model.notify_channels }
					: {}),
			});
			yield this.statusIncident.save({
				adapterOptions: {
					page_id: this.statusPage.id,
					channel_id: this.args.source.id,
				},
			});
			// Prepare status update data.
			const statusUpdateData = {
				message:
					this.model.message ||
					this.intl.t('fs.status_page.incident.resolve.update_description'),
				resolutionNote: true,
				...(this.isASMEnabled ? { notify_channels: this.model.notify_channels } : {}),
			};
			if (this.model.statusId) {
				statusUpdateData.statusId = this.model.statusId;
			}

			// Call the separate task to create and save the status update.
			yield this.saveStatusUpdate.perform(
				this.statusIncident,
				statusUpdateData
			);
			this.args.hideResolveConfirmation();
			this.args.closeModal();
			this.flashMessages.success(
				this.intl.t('fs.status_page.incident.resolve.success')
			);
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			this.statusIncident.rollbackAttributes();
		}
	}).drop())
	resolveStatusIncident;
}

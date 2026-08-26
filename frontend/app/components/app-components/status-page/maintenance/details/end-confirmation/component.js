import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { schedule } from '@ember/runloop';
import { getOwner } from '@ember/application';
import EmberObject, { set } from '@ember/object';
import moment from 'moment';

import { helpdeskDateFormats, helpdeskTimeFormats } from 'freshservice/constants/date-time';
import {
	STATUS_MAINTENANCE_END_FORM_FIELDS,
	END_VALIDATION_MESSAGE_KEYS
} from 'freshservice/constants/common/status-page-maintenance/maintenance';

import { getStatusMaintenanceEndedAtValidations } from 'freshservice/utils/modules/status-page/validations';
import translatePaths from 'freshservice/utils/translate-path-value';

export default class AppComponentsStatusPageMaintenanceEndComponent extends Component {
	@reads('args.statusMaintenance') statusMaintenance;
	@reads('args.statusPage') statusPage;

	@service store;
	@service dateTimeFormats;
	@service flashMessages;
	@service intl;
	@service currentAccount;

	@tracked model;
	formSchema;

	constructor() {
		super(...arguments);
		this.setMaintenanceEndedAtWithValidations();
		this.setFormSchema();
		this.addFocusToEndField();
	}

	/**
	 * Sets up the dynamic form schema with localized date/time formats and min/max date validations
	 */
	setFormSchema() {
		const formSchema = { ...STATUS_MAINTENANCE_END_FORM_FIELDS };

		const endedAtField = formSchema.fields.find((field) => field.name === 'endedAt');
		// Set the max date to current date and min date to the started at date.
		set(endedAtField, 'fieldOptions', {
			...endedAtField.fieldOptions,
			dateFormat: helpdeskDateFormats[this.dateTimeFormats.currentAccount.dateFormat],
			twentyFourHrFormat: helpdeskTimeFormats[this.dateTimeFormats.currentUser.timeFormat],
			maxDate: moment(),
			minDate: moment(this.statusMaintenance.startedAt).startOf('day'),
		});
		const descriptionField = formSchema.fields.find(
			(field) => field.name === 'message'
		);
		set(descriptionField, 'fieldOptions', {
			...descriptionField.fieldOptions,
			workspaceId: this.statusPage.workspaceId,
			insertCannedResponse: true,
			parseCannedResponsePlaceholders: true,
			canShowCannedResponseBackBtn: true,
			model: { id: this.args.source?.id }  // Create minimal object to avoid circular references
		});
		this.formSchema = translatePaths(formSchema, this.intl);
	}

	/**
	 * Initializes the model with endedAt and startedAt fields and attaches validations.
	 */
	get isASMEnabled() {
		return this.currentAccount.hasTempFeature('itom_sp_asm');
	}

	setMaintenanceEndedAtWithValidations() {
		// eslint-disable-next-line ember/no-classic-classes
		this.model = EmberObject.extend({
			endedAt: moment().startOf('minute').toDate(),
			startedAt: this.statusMaintenance.startedAt,
			statusId: null,
			message: null,
			notify_channels: null,
		})
			.reopen(getStatusMaintenanceEndedAtValidations(END_VALIDATION_MESSAGE_KEYS))
			.create(getOwner(this).ownerInjection(), this.isASMEnabled ? { notify_channels: [1] } : {});
	}

	/**
	 * Focuses the "Ended At" date input after render.
	 */
	addFocusToEndField() {
		schedule('afterRender', () => {
			document.querySelector('.date-text-field')?.focus();
		});
	}

	// A separate task for creating and saving the status update model.
	// This encapsulates the logic for creating and saving the status-update record.
	@(task(function* (maintenance, updateData) {
			const statusUpdateModel = this.store.createRecord('status-update', updateData);
			yield statusUpdateModel.save({
				adapterOptions: {
					page_id: this.statusPage.id,
					channel_name: 'maintenance-windows',
					channel_id: this.args.source.id,
					maintenanceId: maintenance.id,
					isMaintenanceUpdate: true,
				}
			});
			return statusUpdateModel;
	}).drop())
	saveStatusUpdate;

	// The main task that orchestrates the entire maintenance ending process.
	// It calls the new saveStatusUpdate task as a sub-task.
	@(task(function* () {
		try {
			if (this.model.get('validations.isInvalid')) {
				return;
			}

			this.statusMaintenance.setProperties({
				endedAt: this.model.endedAt,
				...(this.isASMEnabled ? { notify_channels: this.model.notify_channels } : {}),
			});

			// Save the maintenance first.
			// While ending maintenance manually no need to send notifications.
			yield this.statusMaintenance.save({
				adapterOptions: {
					page_id: this.statusPage.id,
					channel_name: 'maintenance-windows',
					channel_id: this.args.source.id,
					ignoreNotifications: true,
				},
			});

			// Prepare status update data.
			const statusUpdateData = {
				message: this.model.message || this.intl.t('fs.status_page.schedule_maintenance.end.update_description'),
				resolutionNote: true,
				...(this.isASMEnabled ? { notify_channels: this.model.notify_channels } : {}),
			};
			if (this.model.statusId) {
				statusUpdateData.statusId = this.model.statusId;
			}

			// Call the separate task to create and save the status update.
			yield this.saveStatusUpdate.perform(this.statusMaintenance, statusUpdateData);

			this.args.onEndConfirmationSave();
			this.flashMessages.success(
				this.intl.t('fs.status_page.schedule_maintenance.end.success')
			);
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			this.statusMaintenance.rollbackAttributes();
		}
	}).drop())
	endStatusMaintenance;

	@(task(function* () {
		try {
			let statusList = yield this.statusPage.maintenancesUpdateStatuses;
			
			const statusFieldConfig = this.formSchema?.fields.find((field) => field.name === 'statusId');
			if (statusFieldConfig) {
				set(statusFieldConfig, 'options', statusList);
			}
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop())
	setStatusFieldConfig;

}
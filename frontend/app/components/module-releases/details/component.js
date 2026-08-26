import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { buildValidations, validator } from 'ember-cp-validations';
import TCPRDetailsComponent from 'freshservice/Class/components/tcpr/details';

import {DEFAULT_LABEL_FOR_READABLE_FIELDS, MODULE_CONFIG} from 'freshservice/constants/releases/module-config';
import { DEFAULT_ENTITY_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/default';
import {
	RELEASE_EXCLUDED_FIELDS,
	RELEASE_DETAILS_FIELDS_MAP,
	RELEASE_EDIT_FORM
} from 'freshservice/constants/releases/release-property';
import { generateAssociationsConfig, generateAssociationsPermissions } from 'freshservice/constants/releases/associations';
import { WORK_DATES_FORM_SCHEMA } from 'freshservice/constants/releases/details/completion-confirmation-modal';
import translatePaths from 'freshservice/utils/translate-path-value';
import { getStickyTopOffset } from 'freshservice/utils/common';

import { RELEASE_STATUS_OPEN_OR_RESOLVED } from 'freshservice/constants/releases/common';

export default class ModuleReleasesDetailsComponent extends TCPRDetailsComponent {
	@service intl;
	@service moment;
	@service currentUser;
	@service currentAccount;
	summaryFieldLabels = translatePaths(DEFAULT_LABEL_FOR_READABLE_FIELDS, this.intl);
	@service('releases') releasesService;

	@tracked isConfirmationModalOpen = false;

	workDatesConfirmationModalFormSchema = WORK_DATES_FORM_SCHEMA(
		this.currentAccount.accountDateFormat,
		this.currentUser.timeFormat === '24h',
		this.intl
	);

    get breadcrumbs() {
		return  [
			{
			  title: this.intl.t("fs.modules.releases"),
			  testId: 'module-releases-title',
			  linkToPjax: {
				transitionTo: {
				  name: "releases.view.index",
				},
			  },
			},
			{
				title: this.entityHumanDisplayId,
				testId: 'module-releases-details-title'
			}
		];
	}

	get confirmationModalFormValidationSchema() {
		return {
			'workStartDate': [
				validator('presence', true),
				validator('iso-date', {before: this.model.workEndDate, precision: 'time'})
			],
			'workEndDate': [
				validator('presence', true),
				validator('iso-date', {after: this.model.workStartDate, precision: 'time'})
			]
		};
	}

	get isCustomLabelLoading() {
		return this.isFormFieldsLoading;
	}

	get stickyTop() {
		return getStickyTopOffset();
	}

	constructor() {
		const opts = {
			moduleConfig: MODULE_CONFIG,
			abilities: {
				canView: ['view_releases'],
				canPerformBulkAction: ['edit_releases', 'delete_releases'],
				canEdit: ['edit_releases'],
				canDelete: ['delete_releases'],
				canCreateAndUpdateView: ['view_releases'],
			},
			scopedAbilities: {},
			options: {
				generateAssociationsConfig: generateAssociationsConfig,
				generateAssociationsPermissions: generateAssociationsPermissions
			},
			formConstants: {
				excludedFields: RELEASE_EXCLUDED_FIELDS,
				fieldsMap: RELEASE_DETAILS_FIELDS_MAP,
				fieldConfig: DEFAULT_ENTITY_FIELD_CONFIG,
				formType: RELEASE_EDIT_FORM
			},
		};

		super(opts, ...arguments);

		// Triggers :
		// 		1. From `Mark as Completed` quick action
		// 		2. `Status` field value change to `Completed` in property form
		this.setRefsToBlank();
		this.triggerCompletionConfirmationFlow = this._triggerCompletionConfirmationFlow.bind(this);
		this.releasesService.on('completionConfirmationFlow', this, this.triggerCompletionConfirmationFlow);
	}

	@action
	setRefsToBlank() {
		this._confirmationCallback = null;
		this._confirmationRollback = null;
	}

	@action
	_triggerCompletionConfirmationFlow(model, { next: nextAction, rollback: rollbackAction }) {
		this.isConfirmationModalOpen = true;

		// Prefill defaults on load if empty.
		// Empty state for these fields is possible either when planned_start/end_date fields are not filled during creation
		// or wlm feature is not present
		if (!this.model.workStartDate) {
			this.model.workStartDate = this.moment.moment().toISOString(); 									// Current time
		}

		if (!this.model.workEndDate) {
			this.model.workEndDate = this.moment.moment(this.model.workStartDate).add(15, 'minutes').toISOString(); // wsd+15 minutes
		}

		this._confirmationCallback = nextAction;
		this._confirmationRollback = rollbackAction;
	}

	// Modal Submit
	@action
	async completedConfirmationSubmitAction() {
		// 1. Build validations
		const Validations = buildValidations(this.confirmationModalFormValidationSchema);
		this.model.reopen(Validations);

		// 2. Validate the model immediately
		const modelValidation = await this.model.validate();
		const isModelValid = modelValidation.validations.isValid;

		if (isModelValid) {
			// 3. Proceed to next action only if the two work date fields are valid
			await this._confirmationCallback?.(); // >> >> >> >> >>
			this.isConfirmationModalOpen = false;
			this.setRefsToBlank();

			return;
		} else {
			// 4. If invalid, hold the modal open to show warnings.
			this.isConfirmationModalOpen = true;
		}
	}

	// Modal Close
	@action
	completedConfirmationCloseAction() {
		// 1. Rollback work dates to previous saved states
		this.model.workStartDate = this.model.changedAttributes()?.workStartDate?.[0] || this.model.workStartDate;
		this.model.workEndDate = this.model.changedAttributes()?.workEndDate?.[0] || this.model.workEndDate;

		if (this.model.changedAttributes()?.workEndDate?.[0]) {
			this.model.workEndDate = this.model.changedAttributes().workEndDate[0];
		}

		// 2. Status value rollback taken care by the invoking owner (quick action or property form)
		this._confirmationRollback?.();

		// 3. Dismiss the modal
		this.isConfirmationModalOpen = false;
		this.setRefsToBlank();
	}

	@action
	afterSubmitCallback({ changedAttributes }) {
		super.afterSubmitCallback();

		if(('status' in changedAttributes) && RELEASE_STATUS_OPEN_OR_RESOLVED.includes(changedAttributes['status'][1])) {
			this.refreshModel();
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);

		this.releasesService.off('completionConfirmationFlow', this, this.triggerCompletionConfirmationFlow);
	}
}

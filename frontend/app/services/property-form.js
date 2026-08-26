import Service, { inject as service } from '@ember/service';
import Evented from '@ember/object/evented';
import { next, schedule } from '@ember/runloop';
import { isPresent } from '@ember/utils';
import { A } from '@ember/array';
import { tracked } from '@glimmer/tracking';

export default class PropertyFormService extends Service.extend(Evented) {
	@service('details-pane-manager') detailsPaneManager;
	@service router;
	@service currentUser;

	@tracked _brExcludedStatusFieldChoices = A([]);
	@tracked _areDynamicNonModelSchemaFieldsValid = true;

	triggerClosureStatusValidation(status) {
		this.trigger('triggerClosureStatusValidation', status);
	}

	triggerValidationFailure(model) {
		const expandTicketSidebarForValidation =
			this.router.currentRouteName?.includes('tickets.show') && this.currentUser.isCopilotSidebarEnabled(model);
		this.trigger('validationFailure', true);
		if (expandTicketSidebarForValidation) {
			this.detailsPaneManager.expandTicketDetailsSidebarIfCollapsed();
			/**
			 * On onValidationFailure method we have next() runloop to scroll to the first error field.
			 * Becuase of that we need the next and schedule here as well to wait for the DOM to be updated.
			 */
			next(() => {
				schedule('afterRender', () => {
					document
						.querySelector('.tcpr-widgets .properties-body .form-field--has-errors')
						?.scrollIntoView({ block: 'center', behavior: 'smooth', inline: 'nearest' });
				});
			});
		}
	}

	triggerResetCustomFields() {
		this.trigger('resetCustomFields', true);
	}

	triggerMandateFieldsFromCloseFailure(model) {
		this.trigger('mandateFieldsFromCloseFailure', model, true);
	}

	resetDataAfterUpdateSuccess() {
		this.trigger('resetDataAfterUpdateSuccess', true);
	}

	triggerBrExecution() {
		this.trigger('triggerBrExecution');
	}

	triggerDynamicNFSFieldsValidation() {
		this.trigger('triggerDynamicNFSFieldsValidation');
	}

	async modelValidation(model, status, isClcSupportedModule) {
		model.status = parseInt(status);
		if(isClcSupportedModule) {
			await this.triggerMandateFieldsFromCloseFailure(model);
		}
		await this.triggerClosureStatusValidation(status);

		let modelValidation = await model.validate();
		return modelValidation.validations.isValid;
	}

	resetStatusOnFailure(model, prevStatus) {
		if(isPresent(prevStatus)) {
			this.checkAndResetStatus(model, prevStatus);
		}
	}

	checkAndResetStatus(model, statusValue) {
		if(isPresent(statusValue) && model.brExecutor) {
			const statusField = A(model.brExecutor.formFields).findBy('name', 'status');
			const isValueInChoices = statusField.getChoices?.find(choice => choice.id == statusValue);
			if(statusField && !isValueInChoices) {
				statusValue = statusField.getChoices?.[0].id;
			}
			this.modelValidation(model, statusValue);
		}
	}

	get brExcludedStatusFieldChoices() {
		return this._brExcludedStatusFieldChoices;
	}

	set brExcludedStatusFieldChoices(choices) {
		this._brExcludedStatusFieldChoices = A(choices);
	}

	get areDynamicNonModelSchemaFieldsValid() {
		return this._areDynamicNonModelSchemaFieldsValid;
	}

	set areDynamicNonModelSchemaFieldsValid(value) {
		this._areDynamicNonModelSchemaFieldsValid = value;
	}
}

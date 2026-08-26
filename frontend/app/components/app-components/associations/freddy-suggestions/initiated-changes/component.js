/**
 * This component handles the Freddy initiated changes suggestions.
 * It provides functionality to associate and manage suggestions, and update the UI.
 */

import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { assert } from '@ember/debug';
import ModuleFreddySuggestionsComponent from 'freshservice/Class/components/tcpr/module-freddy-suggestions';

const MAX_SUGGESTIONS = 5;
const FREDDY_RCA_SECTION = 'freddy-rca';

export default class InitiatedChangesComponent extends ModuleFreddySuggestionsComponent {
	moduleName = 'change';
	moduleType = 'change_cause';
	maxSuggestions = MAX_SUGGESTIONS;

	@reads('args.model') model;
	@reads('args.moduleAssociationConfig') moduleAssociationConfig;

	@service router;

	get editPermission() {
		return this.currentUser.hasScopedAbilities(
			['edit_ticket_properties'],
			this.model
		);
	}

	constructor() {
		super(...arguments);
		assert('Model is required', this.model);
		assert(
			'Module association config is required',
			this.moduleAssociationConfig
		);

		if (this.model.subject || this.model.description?.string) {
			this.fetchFreddySuggestions.perform();
		}
	}

	/**
	 * Task to associate changes from freddy suggestions selected list or from details side modal as a root cause.
	 * It handles the success and error scenarios.
	 */
	@(task(function* (changesList, areChangesLinkedFromSuggestions) {
		try {
			const selectedIds = changesList.map((item) => item.id);
			let payload = {
				...this.moduleAssociationConfig?.createConfig?.body,
				item_ids: selectedIds,
				type: 'link',
			};
			yield this.model.freddyRcaAssociateChanges(payload);
			if (areChangesLinkedFromSuggestions) {
				this.flashMessages.success(
					this.intl.t(`fs.freddy_suggestions.changes.associate_success`, {
						count: changesList.length
					})
				);
			} else {
				this.flashMessages.success(
					this.intl.t(
						'fs.freddy_suggestions.changes.add_as_initiating_changes_success'
					)
				);
			}
			this.args.linkAssociateItem?.(this.moduleType, changesList, {
				...this.moduleAssociationConfig,
				multiple: true,
			});
			this.resetSelectedAndFilterSuggestions();
		} catch (error) {
			if (error.errors && error.errors[0].detail.code === 'invalid_value') {
				this.flashMessages.danger(error.errors[0].detail.message);
			} else {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			}
		}
	}).drop())
	associateChanges;

	/**
	 * This method removes the 'freddySuggestionSelected' property from each item in the selected list,
	 * and updates the filtered suggestions list.
	 */
	resetSelectedAndFilterSuggestions() {
		this.selectedList.forEach((item) => {
			delete item.freddySuggestionSelected;
		});
		this.selectedList = A([]);
	}

	/**
	 * Action to add initiated changes in associated changes list of ticket.
	 */
	@action
	addInitiatedChanges() {
		this.associateChanges.perform(this.selectedList, true);
	}

	/**
	 * Cancels the details modal.
	 *
	 * This method hides the details modal and resets the current position.
	 */
	@action
	cancelDetailsModal() {
		this.showDetailsModal = false;
		this.currentPosition = null;
	}

	/**
	 * Adds a change as the root cause to the ticket.
	 *
	 * This method performs the associateChanges task with the provided item,
	 * hides the details modal, and resets the current position.
	 *
	 * @param {Object} item - The item to be added as the root cause.
	 */
	@action
	addChangeAsRootCause(item) {
		this.associateChanges.perform([item]);
		this.showDetailsModal = false;
		this.currentPosition = null;
	}

	/**
	 * Scroll to the initiating changes list section.
	 */
	@action
	scrollToSection(element) {
		const scrollToSection = this.router.currentRoute?.queryParams?.scroll_to_section;
		if(scrollToSection === FREDDY_RCA_SECTION) {
			element.scrollIntoView({ behavior: 'smooth', block: 'start', inline: 'nearest' });
		}
	}
}

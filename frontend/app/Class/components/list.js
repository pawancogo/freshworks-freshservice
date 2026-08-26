import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { action } from '@ember/object';
import { assert } from '@ember/debug';
import { schedule } from '@ember/runloop';
import { PRIMARY_STATUS } from 'freshservice/constants/admin/post-incident-reports/templates';
import { scrollAndHighlightElement } from 'freshservice/utils/dom-utils';

/**
 * ListComponent is responsible for managing and displaying a list of items.
 * It handles fetching, toggling, deleting, exporting, and marking items as primary.
 *
 * @class ListComponent
 * @extends Component
 * @param {Object} store - Service to interact with the Ember Data store.
 * @param {Object} flashMessages - Service to display flash messages.
 * @param {Object} intl - Service for internationalization.
 * @param {Object} agentsGroups - Service to fetch agents groups.
 */
export default class ListComponent extends Component {
	@service store;
	@service flashMessages;
	@service intl;
	@service agentsGroups;

	@tracked itemsList = A([]);
	@tracked showDeleteConfirmationModal = false;
	@tracked listItemToBeDeleted;

	constructor(config, ...args) {
		super(...args);
		// Assert mandatory args
		assert('ModuleName is a required argument', config.moduleName);

		this.config = config;
		this.fetchItemsList.perform();
	}

	/**
	 * Task to fetch the list of items.
	 * It fetches data from agentsGroups and itemsList API calls.
	 *
	 * @method fetchItemsList
	 * @returns {Promise} - A promise that resolves to the list of items.
	 */
	@task(function* () {
		let [itemsList] = yield Promise.all([this.store.findAll(this.config.moduleName), this.agentsGroups.taskInstance]);
		this.itemsList = itemsList;
		this.sortItemsByKeys(['primary', 'state', 'title']);
	}).drop()
	fetchItemsList;

	/**
	 * This method sorts the itemsList based on the specified array of keys.
	 * It handles custom sorting logic for specific keys such as 'primary', 'state', and 'title'.
	 * For 'primary' and 'state', it sorts in descending order.
	 * For 'title', it sorts alphabetically.
	 * For other keys, it uses default numerical or string comparison.
	 * If all keys are equal, it maintains the original order.
	 * @param {Array<string>} keys - The array of keys to sort by (e.g., ['state', 'primary']).
	 */
	sortItemsByKeys(keys) {
		this.itemsList = this.itemsList.slice().sort((a, b) => {
			for (let key of keys) {
				if (key === 'primary' || key === 'state') {
					if (a[key] !== b[key]) {
						return b[key] - a[key];
					}
				} else if (key === 'title') {
					if (a[key] !== b[key]) {
						return a[key].localeCompare(b[key]);
					}
				} else {
					if (a[key] !== b[key]) {
						return a[key] > b[key] ? 1 : -1;
					}
				}
			}
			return 0;
		});
	}

	/**
	 * Renders the specified list item after an action has finished.
	 * Scrolls the element into view and highlights it.
	 *
	 * @param {Object} listItem - The list item to render after the action has finished.
	 */
	highlightAfterRender(listItem) {
		schedule('afterRender', () => {
			const element = document.querySelector(`[data-item-id='${listItem.id}']`);
			scrollAndHighlightElement(element, { block: 'center' });
		});
	}

	/**
	 * Action to toggle the state of a item.
	 * Enables or disables the item and saves the updated state.
	 *
	 * @method onToggleListItemState
	 * @param {Object} listItem - The item to toggle.
	 */
	@action
	async onToggleListItemState(listItem) {
		let {
			actions: { toggle },
		} = this.config;
		try {
			listItem.state =
				listItem.state === PRIMARY_STATUS.ENABLED
					? PRIMARY_STATUS.DISABLED
					: PRIMARY_STATUS.ENABLED;
			await listItem.save();
			this.sortItemsByKeys(['primary', 'state', 'title']);
			const messageKey =
				listItem.state === PRIMARY_STATUS.ENABLED
					? toggle.enable_msg_key
					: toggle.disable_msg_key;
			this.flashMessages.success(this.intl.t(messageKey));
			this.highlightAfterRender(listItem);
		} catch (error) {
			this.flashMessages.danger(this.intl.t(toggle.error_msg_key));
			listItem.rollbackAttributes();
		}
	}

	/**
	 * Action to handle the delete callback for a item.
	 * shows the delete confirmation modal.
	 *
	 * @method onDelete
	 */
	@action
	onDelete(listItem) {
		this.listItemToBeDeleted = listItem;
		this.showDeleteConfirmationModal = true;
	}

	/**
	 * Action to confirm the deletion of a item.
	 * Deletes the item and updates the list of items.
	 *
	 * @method onDeleteConfirm
	 * @param {Object} listItem - The item to delete.
	 */
	@action
	async onDeleteConfirm(listItem) {
		let {
			actions: { delete: deleteAction },
		} = this.config;
		try {
			let item = this.store.peekRecord(this.config.moduleName, listItem.id);
			if (item) {
				await item.destroyRecord();
				this.store.unloadRecord(item);
				this.itemsList = this.itemsList.filter(
					(item) => item.id !== listItem.id
				);
				this.showDeleteConfirmationModal = false;
				this.listItemToBeDeleted = null;
				this.flashMessages.success(
					this.intl.t(deleteAction.success_msg_key, {
						itemTitle: listItem.title,
					})
				);
			}
		} catch (error) {
			this.flashMessages.danger(this.intl.t(deleteAction.error_msg_key));
		}
	}

	/**
	 * Action to close the delete confirmation modal.
	 *
	 * @method closeDeleteConfirmationModal
	 */
	@action
	closeDeleteConfirmationModal() {
		this.showDeleteConfirmationModal = false;
		this.listItemToBeDeleted = null;
	}

	/**
	 * Action to export a item.
	 * Calls the export method on the item and displays a success or error message based on the result.
	 *
	 * @method onExport
	 * @param {Object} listItem - The item to export.
	 */
	@action
	async onExport(listItem) {
		let {
			actions: { export: exportAction },
		} = this.config;
		try {
			await listItem[exportAction.memberAction]?.();
			this.flashMessages.success(
				this.intl.t(exportAction.success_msg_key, {
					itemTitle: listItem.title,
				})
			);
		} catch (error) {
			this.flashMessages.danger(this.intl.t(exportAction.error_msg_key));
		}
	}

	/**
	 * Action to set a item as the primary.
	 * Updates the primary status of the items.
	 *
	 * @method onMarkAsPrimary
	 * @param {Object} listItem - The item to mark as primary.
	 */
	@action
	async onMarkAsPrimary(listItem) {
		let {
			actions: { markAsPrimary },
		} = this.config;
		try {
			await listItem[markAsPrimary.memberAction]({ id: listItem.id });
			this.sortItemsByKeys(['primary', 'state', 'title']);
			this.flashMessages.success(
				this.intl.t(markAsPrimary.success_msg_key, {
					itemTitle: listItem.title,
				})
			);
			this.highlightAfterRender(listItem);
		} catch {
			this.flashMessages.danger(this.intl.t(markAsPrimary.error_msg_key));
		}
	}
}

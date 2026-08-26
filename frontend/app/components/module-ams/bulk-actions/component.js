import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { run } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { getOwner } from '@ember/application';
import { set } from '@ember/object';
import { A, isArray } from '@ember/array';
import { pluralize } from 'ember-inflector';
import { isEmpty } from '@ember/utils';
import {
	ALERT_RESOLVED,
	BULK_OPERATION_TYPES,
	CREATE_TICKET_TYPES,
	UPDATE_TICKET_TYPES,
	URLS,
} from 'freshservice/constants/ams/common';
import { alias } from 'macro-decorators';
import { isPresent } from '@ember/utils';
export default class ModuleAmsBulkActionsComponent extends Component {
	@service router;
	@service intl;
	@service modal;
	@service flashMessages;
	@service fetch;
	@service currentAccount;
	@service currentUser;
	@service workspaces;
	@service('alerts') alertService;
	@service agentsGroups;
	@service store;

	@tracked associateTypeModel = '';
	@tracked deleteModalActive = false;
	@tracked unArchiveModalActive = false;
	@tracked associationType = 'existing-incident';

	@alias('modal.showAssociationModal') showAssociationModal;

	// not a direct child but recides as an adjacent child component

	get alertsList() {
		return this.args.model && Object.keys(this.args.model).length > 0
			? A([].concat(this.args.model)) // shorthand for : isArray(model) ? model : [model]
			: A([]);
	}

	get showBulkActionsAsDropdown() {
		return this.args.isDropdownMode && !this.alertService.isMIMImpactsEnabled;
	}
	get isAssociateBtnDisabled() {
		return this.isDifferentWsForAlerts || !this.canShowIncidentAssociation;
	}
	/**
	 * Disable 'Mark as Resolved' button,
	 * when selected alerts are of 'resolved' state
	 */
	get canShowMarkAsResolved() {
		const isNonResolved = (item) => ALERT_RESOLVED !== item.get('state');

		return this.alertsList.any(isNonResolved);
	}

	get canDisableAcknowledge() {
		const isAcknowledged = (item) => Boolean(item.get('acknowledgedBy'));
		return this.alertsList.any(isAcknowledged);
	}

	get canDisableSuppress() {
		const isSuppressed = (item) => item.get('suppressed');
		return this.alertsList.any(isSuppressed);
	}

	/**
	 * Disable 'Associate --> New Incident/Existing Incident' button,
	 * when selected alerts are already associated with an incident.
	 */
	get canShowIncidentAssociation() {
		let isNonAssociated = (item) => isEmpty(item.get('incidentId'));
		return this.alertsList.every(isNonAssociated);
	}

	/**
	 * Disable 'Associate --> New Incident/Existing Incident' button,
	 * when selected alerts are from different workspace in ESM enabled scenario.
	 */
	get isDifferentWsForAlerts() {
		if (!this.currentAccount.isMultiWorkspaceMode) return false;
		const alerts = this.args.model;
		if (isArray(alerts)) {
			const workspaceId = alerts[0]?.get('workspaceId');
			return alerts.some((alert) => alert.get('workspaceId') != workspaceId);
		}
		return false;
	}

	get isModelArray() {
		return isArray(this.args.model);
	}

	get showAcknowledgeDisableTooltip() {
		return this.isModelArray && this.canDisableAcknowledge
	}

	get canShowSuppressDisableTooltip() {
		//Modify this condition when unsuppress is implemented. will get all functionality if same button is going to use
		return this.isModelArray && this.canDisableSuppress
	}

	get showResolveDisableTooltip() {
		return this.isModelArray && !this.canShowMarkAsResolved
	}

	get isAlertArchived() {
		return this.args.model.archived;
	}

	get acknowledgeAlertBtnTextKey() {
		return this.args.model.acknowledgedBy ? 'fs.ams.details.acknowledged' : 'fs.ams.details.acknowledge'
	}

	get suppressAlertBtnTextKey() {
		return this.args.model.suppressed ? 'fs.ams.details.unsuppress' : 'fs.ams.details.suppress'
	}

	/**
 * Acknowledges alerts by performing a bulk update and updating the model.
 *
 * @returns {Promise<void>} A promise that resolves when the acknowledgement is complete.
 */
	@(task(function* () {
		// Get the IDs of unacknowledged alerts from selected alert(s)
		const unAcknowledgedAlertIds = this.alertsList.map((alert) => +alert.get('id'));

		// API call performing task
		const params = {
			alerts: {
				ids: unAcknowledgedAlertIds,
			},
			update_field: 'acknowledged_by',
		};
		const response = yield this.doBulkUpdate.perform(params);

		if (response) {
			const failedIds = response['failed_alert_ids'];
			const flashType = failedIds.length ? 'failure' : 'success';
			const acknowledgedAlertIds = unAcknowledgedAlertIds.filter(
				(id) => !failedIds.includes(id)
			);
			/**
			* Update the 'acknowledgedBy' and 'acknowledgedByName' fields of the acknowledged alerts if present.
			*/
			if (acknowledgedAlertIds.length) {
				const updateAcknowledgeBy = (alert) => {
					if (acknowledgedAlertIds.includes(+alert.get('id'))) {
						set(alert, 'acknowledgedBy', this.currentUser.userId);
						set(alert, 'acknowledgedByName', this.agentsGroups.getAgent(this.currentUser.userId).displayName);
					}
				};

				// Update model and show flash
				this.updateStateInModel(updateAcknowledgeBy);
			}

			this.showFlash({
				operation: 'acknowledge',
				type: flashType,
				failedIds,
				alertsCnt: acknowledgedAlertIds.length
			});
		}
	})
		.drop()) acknowledgeAlerts;


	/**
	 * Suppresses alerts by performing a bulk update and updating the model.
	 *
	 * @returns {Promise<void>} A promise that resolves when the suppression is complete.
	 */
	@(task(function* () {
		/**
		 * Processes the alertsList to determine if all or none of the alerts are suppressed,
		 * collects the IDs of all alerts, and verifies the overall suppression state.
		 *
		 * @returns {Object} An object containing the following properties:
		 *  - toggleSuppressionIds {number[]} IDs of all alerts.
		 *  - suppressionState {boolean} Combined suppression state of all alerts.
		 *  - allSuppressed {boolean} True if all alerts are suppressed, otherwise false.
		 *  - noneSuppressed {boolean} True if none of the alerts are suppressed, otherwise false.
		 */
		const { toggleSuppressionIds, allSuppressed, noneSuppressed } = this.alertsList.reduce((acc, alert) => {
			const isSuppressed = alert.suppressed === true;
			acc.allSuppressed = acc.allSuppressed && isSuppressed;
			acc.noneSuppressed = acc.noneSuppressed && !isSuppressed;
			acc.toggleSuppressionIds.push(+alert.get('id'));
			return acc;
		}, {
			toggleSuppressionIds: [],
			allSuppressed: true,
			noneSuppressed: true
		});
		if (allSuppressed || noneSuppressed) {
			const newSuppressionState = !allSuppressed;
			const params = {
				alerts: {
					// The IDs of the alerts to toggle suppression for
					ids: toggleSuppressionIds,
					// The new suppression state is the opposite of the current state
					suppressed: newSuppressionState,
				},
				// Indicate that the field to update is 'suppressed'
				update_field: 'suppressed',
			};
			const response = yield this.doBulkUpdate.perform(params);
			if (response) {
				const failedIds = response['failed_alert_ids'];
				const flashType = failedIds.length ? 'failure' : 'success';
				const completedToggleAlertSuppressionIds = toggleSuppressionIds.filter(
					(id) => !failedIds.includes(id)
				);
				/**
				 * Update the 'suppressed' field of the suppressed alerts if present.
				 */
				if (completedToggleAlertSuppressionIds.length) {
					const updateSuppress = (alert) => {
						if (completedToggleAlertSuppressionIds.includes(+alert.get('id'))) {
							set(alert, 'suppressed', newSuppressionState);
						}
					};
					// Update model and show flash
					this.updateStateInModel(updateSuppress);
				}
				this.showFlash({
					operation: allSuppressed ? 'unsuppress' : 'suppress',
					type: flashType,
					failedIds,
					alertsCnt: completedToggleAlertSuppressionIds.length
				});
			}
		}
	}).drop()) bulkToggleAlertsSuppressionTask;

	/**
	 * EC task that triggers 'bulkUpdate' collectionAction call on the model
	 */
	@(task(function* (params) {
		let response = yield this.fetch
			.request(URLS.ALERT_BULK_ACTION, {
				method: 'PUT',
				body: params,
			})
			.catch(() => this.showFlash({ type: 'catch' })); // throw error in ui, skip callback

		return response;
	})
		.drop()
		.cancelOn('deactivate'))
	doBulkUpdate;

	/**
	 * Calls 'doBulkUpdate' task for associating given alerts with given incidentId
	 * and triggers callback with response data
	 *
	 * @param associatingIncidentId
	 * @param operation: 'new_incident' | 'existing_incident'
	 * @returns {Promise<void>}
	 */
	async associateAlerts(associatingIncidentId, operation, incidentRefId) {
		let selectedAlertIds = this.getNonAssociatedAlertIds(this.args.model);

		// Skip, if no alerts to associate or if no incident_id to associate with
		if (isEmpty(selectedAlertIds) || isEmpty(associatingIncidentId)) {
			return;
		}

		// API call performing task
		let params = {
			alerts: {
				ids: selectedAlertIds,
				incident_id: associatingIncidentId,
				incident_ref_id: +incidentRefId,
			},
			update_field: 'incident_id',
		};
		let response = await this.doBulkUpdate.perform(params);

		// Handle response
		if (response) {
			let failedIds = response['failed_alert_ids'];

			const createIncidentAssociationUpdater = (alertIds, incidentId) => {
				return (alert) => {
					if (alertIds.includes(+alert.get('id'))) {
						this.store.pushPayload('alert', {
							alerts: [{
								id: alert.get('id'),
								incident_id: incidentId
							}]
						});
					}
				}
			};

			if (failedIds.length === 0) {
				// all success
				let updateIncidentId = createIncidentAssociationUpdater(selectedAlertIds, associatingIncidentId);

				// Update model and show flash
				this.updateStateInModel(updateIncidentId);
				this.showFlash({
					operation,
					type: 'success',
					alertsCnt: selectedAlertIds.length
				});
			} else {
				// partial success
				failedIds = failedIds.map(Number);
				let associatedAlertIds = selectedAlertIds.filter(
					(id) => !failedIds.includes(id)
				);
				let updateIncidentId = createIncidentAssociationUpdater(associatedAlertIds, associatingIncidentId);

				// Update model and show flash
				this.updateStateInModel(updateIncidentId);
				this.showFlash({
					operation,
					type: 'failure',
					failedIds: failedIds,
				});
			}
		}
		this.isModelArray &&
			this.alertService.mapIncidentToAlerts.perform(this.args.model);
	}

	/**
	 * Returns a list of alert id integers
	 */
	getSelectedAlertIds(model) {
		return model && this.alertsList.map((alert) => +alert.get('id'));
	}

	getNonAssociatedAlertIds() {
		return this.alertsList
			.filter(
				(alert) =>
					!(
						isPresent(alert.get('incidentId')) &&
						ALERT_RESOLVED === alert.get('state')
					)
			)
			.map((alert) => {
				return +alert.get('id');
			});
	}
	/**
	 * Returns a list of unresolved alert id integers
	 */
	getUnResolvedAlertIds(model) {
		let filterAndMap = (alerts) => {
			return alerts
				.filter((alert) => ALERT_RESOLVED !== alert.get('state'))
				.map((alert) => +alert.get('id'));
		};

		return model && filterAndMap(this.alertsList);
	}

	/**
	 * 	Executes the given update function on the model
	 */
	updateStateInModel(updateFn) {
		this.alertsList.forEach(updateFn);
	}

	/**
	 * Helper that displays toastr messages
	 *
	 * @param operation:String - 'resolve' | 'new_incident' | 'existing_incident' | 'suppress' | 'unsuppress'
	 * @param type:String      - 'success' | 'failure' | 'catch'
	 * @param failedIds:[]
	 * @param alertsCnt: number
	 */
	showFlash({ operation, type, failedIds = [], alertsCnt }) {
		let failureMsg = null;
		const commonFailureMsg = this.intl.t('fs.errors.something_went_wrong');
		const suffix = this.isModelArray ? '' : '_details';
		const operation_type = BULK_OPERATION_TYPES[operation + suffix];
		const translationKey = `fs.ams.bulk_actions.${type}.${operation_type}`;

		run.next(() => {
			switch (type) {
				case 'success':
					this.flashMessages.success(this.intl.t(translationKey, { alert_count: alertsCnt }));
					break;
				case 'failure':
					failureMsg = this.intl.t(translationKey, { ids: failedIds });
					this.flashMessages.danger(failureMsg, { timeout: 10000 });
					break;
				case 'catch':
					this.flashMessages.danger(commonFailureMsg);
					break;
			}
		});
	}

	get isOneAlertSelcted() {
		return this.alertsList.length === 1;
	}

	navigateToAlertsList() {
		this.router.transitionTo('alerts.view');
	}

	refreshAlertList() {
		getOwner(this).lookup('route:alerts.view.show').refresh();
	}

	bulkDeleteAlert() {
		let alertIds = this.getSelectedAlertIds(this.args.model);
		const deleteUrl = this.intl.formatMessage(URLS.ALERT_BULK_DELETE, {
			alertIds: alertIds.toString(),
		});
		this.fetch
			.request(deleteUrl, {
				method: 'DELETE',
			})
			.then(() => {
				this.deleteModalActive = false;
				this.refreshAlertList();
				this.flashMessages.success(this.intl.t('fs.ams.list_delete_success'));
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.ams.list_delete_failure'));
			});
	}

	deleteSingleAlert() {
		let alertIds = this.getSelectedAlertIds(this.args.model);
		const deleteUrl = this.intl.formatMessage(URLS.ALERT_DELETE, {
			alertId: alertIds[0],
		});
		this.fetch
			.request(deleteUrl, {
				method: 'DELETE',
			})
			.then(() => {
				this.deleteModalActive = false;
				if (this.router.currentRouteName === 'alerts.index') {
					this.refreshAlertList();
				} else {
					this.navigateToAlertsList();
				}
				this.flashMessages.success(this.intl.t('fs.ams.detail_delete_success'));
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.ams.detail_delete_failure'));
			});
	}

	@action
	deleteAlert() {
		if (this.isOneAlertSelcted) {
			this.deleteSingleAlert();
		} else {
			this.bulkDeleteAlert();
		}
	}

	@action
	async toggleAlertSuppression() {
		if (Array.isArray(this.args.model)) {
			await this.bulkToggleAlertsSuppressionTask.perform();
		} else {
			try {
				let successMsg;
				if (this.args.model.suppressed) {
					successMsg = this.intl.t('fs.ams.bulk_actions.success.unsuppressed_alert');
					await this.args.model.unsupress();
				} else {
					successMsg = this.intl.t('fs.ams.bulk_actions.success.suppressed_alert');
					await this.args.model.supress();
				}
				this.args.model.reload();
				this.flashMessages.success(successMsg);
			} catch (e) {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		}
	}
	/**
	 * Calls 'doBulkUpdate' task for resolving given alerts
	 * and triggers callback with response data
	 *
	 * @returns {Promise<void>}
	 */
	@action
	async markAsResolved() {
		let unResolvedAlertIds = this.getUnResolvedAlertIds(this.args.model);
		// API call performing task
		let params = {
			alerts: {
				ids: unResolvedAlertIds,
			},
			update_field: 'state',
		};
		let response = await this.doBulkUpdate.perform(params);

		// Handle response
		if (response) {
			let selectedAlertIds = this.getSelectedAlertIds(this.args.model);
			let failedIds = response['failed_alert_ids'];
			let resolvedIds = [];

			if (failedIds.length === 0) {
				// all success
				resolvedIds = selectedAlertIds;
				this.showFlash({
					operation: 'resolve',
					type: 'success',
					alertsCnt: selectedAlertIds.length
				});
			} else {
				// partial success
				resolvedIds = selectedAlertIds.filter((a) => !failedIds.includes(a));
				this.showFlash({
					operation: 'resolve',
					type: 'failure',
					failedIds: failedIds,
				});
			}

			// Callback
			this.callback({ operation: 'resolve', values: resolvedIds });
		} else {
			// skipping callback on error
		}
	}

	/**
	 * Proxies 'bulkActionsCallback' action passed in from the parent component
	 *
	 * @param data:Object
	 * {
	 * operation: 'resolved' | 'new_incident' | 'new_major_incident' | 'existing_incident' | 'existing_major_incident',
	 * values: []
	 * }
	 * @returns {Promise<void>}
	 */
	@action
	async callback(data) {
		if (data.operation === 'resolve' && data.values) {
			let resolvedIds = data.values;
			let isResolved = (alert) => resolvedIds.includes(+alert.get('id'));

			// Update model
			let updateState = (alert) =>
				isResolved(alert) && set(alert, 'state', ALERT_RESOLVED);

			this.updateStateInModel(updateState);
		} else if (CREATE_TICKET_TYPES.includes(data.operation) && data.values) {
			this.showAssociationModal = false;
			let newIncidentId = data.values.displayId;
			const newIncidentRefId = data.values?.refId;
			// Note: New ticket creation success.
			// As next step, proceeding with associating this new ticket with the selected alerts.
			await this.associateAlerts(
				newIncidentId,
				data.operation,
				newIncidentRefId
			);
		} else if (UPDATE_TICKET_TYPES.includes(data.operation) && data.values) {
			this.showAssociationModal = false;
			let existingIncidentId = data.values.displayId;
			const existingIncidentRefId = data.values?.refId;

			// Note: New ticket creation success.
			// As next step, proceeding with associating this new ticket with the selected alerts.
			await this.associateAlerts(
				existingIncidentId[0],
				data.operation,
				existingIncidentRefId
			);
		}

		// callback is only sent for list page, detail page not needed
		if (this.args.bulkActionsCallback) {
			this.args.bulkActionsCallback(data);
		}
	}

	@action
	async unarchiveAlert() {
		//note : Need to handle differently when bulk actions are introduced for archived alerts as it will come as an array
		try {
			const successMsg = this.intl.t(
				'fs.ams.bulk_actions.success.restored_alert'
			);
			await this.args.model.unarchiveAlert();
			this.unArchiveModalActive = false;
			this.flashMessages.success(successMsg);
			this.args.model.reload();
		} catch (e) {
			const failureMsg = this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(failureMsg);
		}
	}

	@action
	acknowledgeBulkAlerts() {
		this.acknowledgeAlerts.perform();
	}

	@action
	toggleUnArchiveModal(flag) {
		this.unArchiveModalActive = flag;
	}

	@action
	toggleDeleteModal(flag) {
		this.deleteModalActive = flag;
	}

	@action
	toggleAssociationModal(flag) {
		this.showAssociationModal = flag;
	}
}

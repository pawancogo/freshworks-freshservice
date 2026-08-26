import Component from "@glimmer/component";
import EmberObject, { get, computed, set, setProperties } from '@ember/object';
import { isPresent } from '@ember/utils';
import Table from 'ember-light-table';
import { PO_TABLE_COLUMNS, STATUSCODES, CLOSEDSTATUSCODE, PARTLY_REC_STATUSCODE, CANCELLED_STATUSCODE, REJECTED_STATUSCODE, ALLOWED_STATUS, ORDERED_STATUSCODE, RECEIVED_STATUSCODE, D42_ACTIONS_CONFIG } from 'freshservice/constants/purchase-orders/details';
import { inject as service } from '@ember/service';
import { sort } from '@ember/object/computed';
import { openUrl } from 'freshservice/utils/common';
import { camelize, dasherize } from "@ember/string";
import { reads } from '@ember/object/computed';
import poUtil from 'freshservice/utils/po-utils';
import { task } from 'ember-concurrency';
import {
	DEPARTMENT_FIELD
} from 'freshservice/constants/purchase-orders/new';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class Details extends Component {
	@service currentAccount;
	@service intl;
	@service fetch;
	@service flashMessages;
	@service currentUser;
	@service router;
	@service store;



	@tracked currentStatusCode = null;
	@tracked showMoveWorkspaceModal = false;
	@tracked showReceiveFlowModal = false;
	@tracked isInventorySelectionModalOpen = false;

	@reads('args.model.purchaseOrder.statusActions') statusActions;
	//Below is the list of status codes for which we show ordered vs received columns
	@reads('currentAccount.currencySymbol') helpdeskCurrency;
	@reads('args.model.purchaseOrder.poCurrency.symbol') currencySymbol;

	dir = 'asc';
	sortBy = 'name';
	closedStatusCode = CLOSEDSTATUSCODE;
	allowedStatus = ALLOWED_STATUS;
	moveWorkspaceModel = EmberObject.create({ workspaceId: '' });

	constructor() {
		super(...arguments);
	}

	get purchaseOrder() {
		return this.args.model.purchaseOrder;
	}

	get isD42Enabled() {
		return this.currentAccount.hasTempFeature('itam_powered_from_device42');
	}

	// D42 Actions dropdown logic
	get shouldShowActionsDropdown() {
		const status = this.purchaseOrder.status;
		
		// First check if status qualifies for actions
		const statusQualifies = [ORDERED_STATUSCODE, PARTLY_REC_STATUSCODE, RECEIVED_STATUSCODE].includes(status)
		
		if (!statusQualifies) {
			return false;
		}
		
		// Then check if there are actually any actions available after filtering
		return this.actionsDropdownOptions.length > 0;
	}

	get isStatusDropdownDisabled() {
		const status = this.purchaseOrder.status;
		// Disable status dropdown for terminal states
		return [CLOSEDSTATUSCODE, CANCELLED_STATUSCODE, REJECTED_STATUSCODE].includes(status);			   
	}

	get shouldHideAssociateItems() {
		
		// Hide associate_items if all items are D42 software (can't associate software items)
		return !this.isAssetAssociationEnabled;
	}

	get actionsDropdownOptions() {
		const status = this.purchaseOrder.status;		
		const config = D42_ACTIONS_CONFIG[status];
		const filteredConfig = config.filter(action => {
			// Hide associate_items if shouldHideAssociateItems is true
			if (action.key === 'associate_items' && this.shouldHideAssociateItems) {
				return false;
			}
			return true;
		});
		
		return filteredConfig.map(action => ({
			key: action.key,
			label: this.intl.t(action.labelKey)
		}));
	}
	get purchaseOrderFields() {
		return this.args.model.purchaseOrderFields;
	}
	get canMoveWorkspace() {
		return this.currentUser.hasAbilities(['create_and_edit_purchase_orders'], this.purchaseOrder.workspaceId) &&
			this.statusActions.update && this.currentAccount.isMultiWorkspaceMode;
	}
	@computed('currencySymbol', 'helpdeskCurrency')
	get showHelpdeskCurrencyCost() {
		return (this.currencySymbol === this.helpdeskCurrency) ? false : true;
	}

	@computed('sortBy', 'dir')
	get sortingKey() {
		return [this.sortBy + ":" + this.dir]
	}

	@computed('purchaseOrder.allowedStatus')
	get statusCodes() {
		let allowedStatus = {};
		let allowedStatusIds = this.purchaseOrder.allowedStatus;
		Object.keys(STATUSCODES).forEach((item) => {
			if (allowedStatusIds.includes(parseInt(item))) {
				allowedStatus[item] = STATUSCODES[item];
			}
		})
		return allowedStatus;
	}
	
	@computed('purchaseOrder.status')
	get disableStatusChange() {
		return this.purchaseOrder.status == CLOSEDSTATUSCODE || this.purchaseOrder.status == PARTLY_REC_STATUSCODE || this.purchaseOrder.status == REJECTED_STATUSCODE || this.purchaseOrder.status == CANCELLED_STATUSCODE;
	}

	@sort('purchaseOrder.purchaseItems', 'sortingKey')
	sortedModel
	
	@computed('purchaseOrder.{totalCost,poConversionRate}')
	get helpdeskCost() {
		let totalPOCost = this.purchaseOrder.totalCost;
		let convRate = this.purchaseOrder.poConversionRate;
		return poUtil.roundFloat(totalPOCost / (convRate ? convRate : 1), 2);
	}
	
	@computed('currentStatusCode','purchaseOrder.status')
	get currentStatus() {
		return STATUSCODES[this.purchaseOrder.status].value;
	}

    @computed('purchaseOrder.status')
	get isRecieveSidebarEnabled() {
		return this.purchaseOrder.status == 25 || this.purchaseOrder.status == 30;
	}

    @computed('purchaseOrder.allowedActions')
	get isAtiEnabled() {
		return this.purchaseOrder.allowedActions ? this.purchaseOrder.allowedActions.includes("add_to_inventory") : false;
	}

	@computed('purchaseOrder.allowedActions')
	get isAssetAssociationEnabled() {
		return this.purchaseOrder.allowedActions ? this.purchaseOrder.allowedActions.includes("associate_inventory") : false;
	}
	
	get subTotal() {
		let total = this.purchaseOrder.purchaseItems.reduce((a, b) => a + (b['total_cost'] || 0), 0);
		return poUtil.roundFloat(total, 2);
	}

	get downloadUrl() {
		return `${this.fetch.host}purchase_orders/${this.purchaseOrder.id}/generate_pdf`;
	}

	get workspaces(){
		return this.currentUser.getPrivilegedWorkspaces('create_and_edit_purchase_orders', false, false).filter(ws => +ws.id !== this.purchaseOrder.workspaceId);
	}

	get modelLoaded() {
		let isLoaded = this.purchaseOrder.customFields ? true : false;
		return isLoaded;
	}

    get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.purchase_orders.purchase_orders"),
				testId: "go-to-po-list-page",
				linkToPjax: {
					transitionTo: {
						name: "purchase_orders"
					}
				}
			},
			{
				title: this.purchaseOrder.poNumber,
				testId: "po-id"
			}
		];
	}

    @computed('currentStatus', 'currencySymbol')
	get columns() {
		// Get translated column header keys
		let translateColumnLabels = (column) => {
			if(this.allowedStatus.indexOf(this.purchaseOrder.status) != -1){
				if(column.valuePath === 'received' || column.valuePath === 'pending'){
					column.hidden = false;
				}else if(column.valuePath === 'quantity'){
					column.hidden = true;
				}
			}else{
				if(column.valuePath === 'received' || column.valuePath === 'pending'){
					column.hidden = true;
				}else if(column.valuePath === 'quantity'){
					column.hidden = false;
				}
			}

			if (isPresent(column.labelKey)) {
				if (column.valuePath === 'total_cost' || column.valuePath === 'cost') {
					column.label = `${this.intl.t(column.labelKey)} (${this.currencySymbol})`;
				} else {
					column.label = this.intl.t(column.labelKey);
				}
			}
			return column;
		};
		const setUpColumnLabels = (column) => {
			if(column.isCurrencyField) {
				column.separator = this.purchaseOrder.currencySeparator;
			}

            return translateColumnLabels(column);
		}
		return PO_TABLE_COLUMNS.map(setUpColumnLabels)
	}
	
	@computed('sortedModel', 'columns')
	get table() {
		let table = Table.create({ columns: this.columns, rows: this.sortedModel, enableSync: true });
		let sortColumn = table.get('allColumns').findBy('valuePath', this.sortBy);
		if (sortColumn) {
			sortColumn.set('sorted', true);
			sortColumn.set('ascending', this.isAscending);
		}
		return table;
	}

	@action		
	openLegacyUrl(type, event) {
		event.preventDefault();
		switch (type) {
			case 'user':
				openUrl('users', get(this.purchaseOrder, 'createdBy.id'), true);
				return;
			case 'vendor':
				openUrl('vendors', get(this.purchaseOrder, 'vendor.id'), true);
				return;
			default:
				return;
		}
	}

	@action
	isComponetAllowed(fieldName) {
		set(this, 'singleWayBindedData', fieldName);
		return (fieldName === 'name' || fieldName === 'po_number' || fieldName == 'workspace_id') ? false : true;
	}

	@action
	getFieldComponent(pof) {
		let componentName;
		if (pof.name === 'vendor_id' || pof.name === 'shipping_address') {
			componentName = pof.name;
		} else {
			componentName = dasherize(pof.domType)
		}
		return `module-purchase-orders/custom-fields/${componentName}-field`;
	}

	@action
	getDynamicTitle(pof) {
		return pof.custom || pof.name === DEPARTMENT_FIELD ? pof.label : this.intl.t(`fs.purchase_orders.${pof.name}`);
	}

	@action
	getDynamicValue(pof) {
		let value;
		let purchaseOrder = this.purchaseOrder;

		if (pof.custom && purchaseOrder.customFields) {
			if (pof.domType === 'dropdown_blank') {
				let choiceId = get(purchaseOrder.customFields, pof.name);
				let choices = pof.choices.find(obj => {
					return obj._id == choiceId;
				});
				value = choices ? choices.value : null;
			} else {
				value = get(purchaseOrder.customFields, pof.name);
			}
		} else if (pof.name === 'vendor_id') {
			value = purchaseOrder.vendorDetails;
		} else if (pof.name === DEPARTMENT_FIELD) {
			value = get(purchaseOrder.department, 'name');
		} else if (pof.name === 'shipping_address') {
			value = {};
			value.shippingAddress = purchaseOrder.shippingAddress;
			value.billingAddress = purchaseOrder.billingAddress;
		} else if (pof.name === 'currency_code') {
			value = get(purchaseOrder, 'poCurrency.name');
		} else {
			value = get(purchaseOrder, camelize(pof.name));
		}
		return value
	}

	@action
	cancelEvents(dropdown) {
		dropdown.actions.close();
	}

	@action
	handleActionsDropdownClick(actionKey, dropdown) {
		dropdown.actions.close();
		
		if (actionKey === 'receive_items') {
			// Trigger the same functionality as the Receive items button
			this.triggerReceiveItemsModal();
		} else if (actionKey === 'associate_items') {
			this.isInventorySelectionModalOpen = true;
		}
	}

	@action
	triggerReceiveItemsModal() {
		// For D42 accounts, show the ReceiveFlow modal
		this.showReceiveFlowModal = true;
	}
	
	@action
	closeInventorySelectionModal() {
		this.isInventorySelectionModalOpen = false;
	}
	
	@action
	handleReceiveModalToggle(isOpen) {
		if (!isOpen) {
			this.showReceiveFlowModal = false;
		}
	}

	@action
	updateStatusClicked(statusCode, dropdown) {
		dropdown.actions.close();
		if (STATUSCODES[statusCode].key === 'closed') {
			set(this, 'confirmClosePO', true);
		}
		else {
			this.updateStatus(statusCode);
		}
	}

	@action
	onColumnClick(column) {
		if (column.sorted) {
			setProperties(this, {
				dir: column.ascending ? 'asc' : 'desc',
				isAscending: column.ascending,
				sortBy: column.get('valuePath'),
			});
		}
	}
	
	@action
	deletePurchaseOrder() {
		this.purchaseOrder.destroyRecord().then(() => {
			set(this, 'deletePOModal', false);
			this.flashMessages.success(this.intl.t('fs.purchase_orders.deleted'));
			this.router.transitionTo('purchase_orders.index');
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}

	@action
	showDeletePOConfirmation(event) {
		event.preventDefault();
		set(this, 'deletePOModal', true);
	}

	@task(function* (moveWorkspaceModel) {
		this.showMoveWorkspaceModal = false;
		yield this.fetch.request(`purchase_orders/${this.purchaseOrder.id}/move_workspace`, {
			method: 'PUT',
			body: { workspace_id: parseInt(moveWorkspaceModel.workspaceId) }
		}).then((res) => {
			set(this.moveWorkspaceModel, 'workspaceId', '');
			set(this.purchaseOrder, 'workspaceId', res.purchase_order.workspace_id);
			set(this.purchaseOrder, 'workspace', this.store.peekRecord('workspace', res.purchase_order.workspace_id));
			this.flashMessages.success(this.intl.t('fs.purchase_orders.updated'));
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).drop() moveWorkspace;

	@action
	updateStatus(statusCode) {
		//TODO: Convert this into a concurrent task after figuring out confirm pop up case.
		const purchaseOrders = {
			ids: [+this.purchaseOrder.id],
			status: STATUSCODES[statusCode].key
		}
		this.purchaseOrder.changeStatus( { purchase_orders: purchaseOrders } )
			.then(() => {
				this.purchaseOrder.reload();
				this.flashMessages.success(this.intl.t('fs.purchase_orders.updated'));
				switch(purchaseOrders.status){
					case 'closed':
						set(this, 'confirmClosePO', false);
						break;
					case 'cancelled':
						this.purchaseOrder.getAllApprovals().then((data) => {
							set(this,'purchaseOrder.approvals', data);
						});
						break;
				}
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				set(this, 'confirmClosePO', false);
			});
	}
}
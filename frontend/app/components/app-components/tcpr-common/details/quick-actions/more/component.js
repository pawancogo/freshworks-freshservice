import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { loc } from '@ember/string';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { A } from '@ember/array';
import { task } from 'ember-concurrency';
import { openUrl } from 'freshservice/utils/common';
import BrActionState from 'freshservice/utils/br-action-state-util';
import { pluralize } from 'ember-inflector';
import { MOVE_BR_SUPPORTED_MODULES } from 'freshservice/constants/business-rule-executor';

const PRINT_SUPPORTED_MODULES = ['change'];
const DEFAULT_MOVE_BR_STATE = { hidden: false, editable: true };
export default class EntityDetailsQuickActionsMoreComponent extends Component {
	@service router;
	@service currentUser;
	@service intl;
	@service('keyboard-shortcuts.pcr-details') pcrDetailsShortcutsService;
	
	@tracked moreActionType;
	@tracked showConfirmation;
	@tracked isDeleteLikeAction; // will be true for delete, deleteForever, restore actions
	@tracked isShowPage;
	@tracked canShowMoveWsModal = false;
	@tracked bRmoveEntityWsStates = new BrActionState();

	moduleConfig = this.args.moduleConfig;
	module = this.moduleConfig.module;
	modulePlural = pluralize(this.moduleConfig.module);
	isPrintSupportedModule = PRINT_SUPPORTED_MODULES.includes(this.module);

	get moveableWorkspaces() {
		return this.currentUser.getPrivilegedWorkspaces(`create_${this.modulePlural}`);
	}

	get isMoveDisabled() {
		return this.moveableWorkspaces.length <= 1 || !this.args.permissions?.canMove || !this.bRmoveEntityWsStates.editable;
	}

	get entityModelAsArray() {
		return A([this.args.model]);
	}

	get hasMoveV2Enabled() {
		return MOVE_BR_SUPPORTED_MODULES.includes(this.module);
	}

	get canShowMoveAction() {
		return this.args.moreConfig.canMove && !this.bRmoveEntityWsStates.hidden
	}

	constructor() {
		super(...arguments);
		this.applyBrStates();
	}

	@action
	applyBrStates() {
		const { hidden, editable } = this.args.model?.brFieldStates?.move_entity_ws || DEFAULT_MOVE_BR_STATE;
		this.bRmoveEntityWsStates.hidden = hidden;
		this.bRmoveEntityWsStates.editable = editable;
	}

	@action
	onAddTimeEntryClick(dropdown) {
		// Using the callback from keyboard shortcuts service to trigger Add Time
		this.pcrDetailsShortcutsService.quickActionAddTimeCB?.();
		dropdown?.actions.close();
	}

	@action
	renderDeleteComponent(actionType, dropdownElem, shouldShowConfirm) {
		this.moreActionType = actionType;
		this.showConfirmation = shouldShowConfirm;
		this.isDeleteLikeAction = true;

		this.isShowPage = (actionType === 'restore');

		dropdownElem?.actions?.close();
	}

	@action
	resetDeleteRelatedAttrs() {
		this.moreActionType = this.showConfirmation = this.isDeleteLikeAction = null;
		this.isDeleteLikeAction = false;

		this.showConfirmation = false;

		this.isShowPage = false;
	}

	@(task(function* (dropdownElement) {
		yield openUrl(loc(this.moduleConfig.PRINT_CHANGE_URL, [this.args.model.displayId]), null, true);
		dropdownElement?.actions.close();
	}).drop()) printEntity;

	@action
	onActionSuccessCallback() {
		this.resetDeleteRelatedAttrs();

		this.args.redirectCB?.();
	}

	@action
	toggleMoveWsModal() {
		this.canShowMoveWsModal = !this.canShowMoveWsModal;
	}

	@action
	moveSuccessCb() {
		this.toggleMoveWsModal();
		this.args.refreshModel();
	}
}

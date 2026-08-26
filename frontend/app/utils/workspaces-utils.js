import { ROLE_SCOPES, GROUPS_SCOPE_ID } from 'freshservice/constants/workspace/common';
import { handleException } from 'freshservice/utils/roles-utils';

const validateRoles = (roleFields) => {
	let isValid = true;
	roleFields.forEach((role)=>{
		if(!role.fieldName || role.selectedFieldChoice.length === 0 || role.conditionName === '' || role.selectedConditionChoice.length === 0) {
			role.isIncompleteField = true;
			isValid = false;
		}
		if(role.conditionName === GROUPS_SCOPE_ID && (!role.selectedGroups || role.selectedGroups.length === 0)) {
			role.isIncompleteField = true;
			isValid = false;
		}
	});
	return { isValid: isValid, roleFields: roleFields };
}

const constructRolesRequestData = (roleFields, workspaceId) => {
	const roles = [];
	roleFields.forEach((role)=>{
		let currentRole = {
			role_id: +role.fieldName,
			assignment_scope: ROLE_SCOPES[role.conditionName]
		}
		if(workspaceId) {
			currentRole.workspace_ids = [+workspaceId]; // For client ACL Enabled for ITSM, we need to send the workspace ID as an array for each role
		}
		if(role.conditionName === GROUPS_SCOPE_ID) {
			currentRole.groups = role.selectedGroups.map((id) => +id);
		}
		roles.push(currentRole);
	});
	return roles;
}

const getRolesScopeOperators = (intl) => {
	return [
		{ value: 0, text: intl.t('fs.roles.accross_the_workspace') },
		{ value: 1, text: intl.t('fs.roles.groups_in_workspace') },
		{ value: 2, text: intl.t('fs.roles.in_groups') },
		{ value: 3, text: intl.t('fs.roles.items_assigned_to_them') }
	];
}

function handleMovePartialFailure(args, errors, count, intl) {
	args.updateModal('bulkFailedItemsInfo', errors);
	args.updateModal('bulkSelectedItems', args.selectedEntities);

	const recordLinkMsg = intl.t('fs.tcpr_common.move_workspace.click');
	const moduleName = count == 1 ? args.config.module : args.config.modulePlural;
	return [
		{ text: intl.t('fs.tcpr_common.move_workspace.move_error_msg', { count, module: moduleName }) },
		{
			link: {
				text: recordLinkMsg,
				action: args.toggleErrorsModal,
			}
		}
	];
}

function isFailureInBulkMove(failedCount) {
return failedCount && failedCount >= 1;
}

function handleMoveErrors(e, {
	flashMessages,
	intl,
	moduleConfig,
}) {
	function displayFailureMessage (errors, count) {
		this.args.updateModal('bulkFailedItemsInfo', errors);
		this.args.updateModal('bulkSelectedItems', this.args.selectedEntities);

		const recordLinkMsg = this.intl.t('fs.tcpr_common.move_workspace.click');
		const moduleName = count == 1 ? this.args.config.module : this.args.config.modulePlural;
		return [
			{ text: this.intl.t('fs.tcpr_common.move_workspace.move_error_msg', { count, module: moduleName }) },
			{
				link: {
					text: recordLinkMsg,
					action: this.args.toggleErrorsModal,
				}
			}
		];
	}

	const errors = e.errors;
	if (errors) {
		let failedIdsLength = errors.reduce((acc, item) => {
			return item?.ids ? acc.concat(item.ids) : acc;
		}, []).length;
		if (failedIdsLength >= 1) {
			let errorMsg = displayFailureMessage.call(this, errors, failedIdsLength);
			flashMessages.danger(null, { messages: errorMsg, sticky: true });
			return;
		}
		if (errors[0]?.code === 'move_access_denied') {
			flashMessages.danger(intl.t('fs.bulk_actions.error_heading.move_access_denied', { module: moduleConfig.modulePlural }));
			return;
		}
		if (errors[0]?.field === 'business_rules') {
			flashMessages.danger(intl.t('fs.bulk_actions.error_heading.move_business_rules_violated', { module: moduleConfig.modulePlural }));
			return;
		}
		handleException({
			errors,
			fallbackLocaleKey: 'fs.errors.something_went_wrong',
			flashMessages,
			intl
		});
	} else if (e.code === 'access_denied') {
		flashMessages.danger(intl.t('fs.bulk_actions.error_heading.move_access_denied', { module: moduleConfig.modulePlural }));
	} else {
		flashMessages.danger(intl.t('fs.errors.something_went_wrong'));
	}
}

function handleMoveWorkspaceSuccess(response, {
	intl,
	flashMessages,
	isTicketModule,
	isSingleAction,
	args,
	translatedCapitalizedModuleName,
	translatedCapitalizedModulePlural,
	failedEntityIdsFn,
	closeModal,
	isFromAlterWorkspace
}) {
	const failedIds = failedEntityIdsFn(response?.errors);
	const failedIdsCount = failedIds?.length;

	if (isFailureInBulkMove(failedIdsCount)) {
		if (!isFromAlterWorkspace) { // Other than Ticket, Change and Problem modules (Only move v2 supported modules from alter workspace)
			const failMsg = intl.t('fs.tcpr_common.move_workspace.error_msg');
			flashMessages.danger(`${failMsg} - ${failedIds.toString()}`);
		} else {
			const errorMsg = handleMovePartialFailure(args, response?.errors, failedIdsCount, intl);
			flashMessages.danger(null, { messages: errorMsg, sticky: true });
		}
		return;
	}
	let toasterMsg;
	if (isSingleAction) {
		toasterMsg = intl.t(args.successToasterKey, {
			module: translatedCapitalizedModuleName,
			modulePlural: translatedCapitalizedModulePlural
		});
	} else {
		let toasterMsgKey;
		if (isTicketModule) {
			toasterMsgKey = response?.failed_items?.length ? args?.partialSuccessToasterKey : args.successToasterKey;
		} else {
			toasterMsgKey = args.successToasterKey;
		}

		toasterMsg = intl.t(toasterMsgKey, {
			module: translatedCapitalizedModuleName,
			modulePlural: translatedCapitalizedModulePlural
		});
	}
	flashMessages.success(toasterMsg);

	args.callback?.();
	closeModal();
}

export {
	validateRoles,
	constructRolesRequestData,
	getRolesScopeOperators,
	handleMoveWorkspaceSuccess,
	handleMoveErrors,
	handleMovePartialFailure,
	isFailureInBulkMove,
}
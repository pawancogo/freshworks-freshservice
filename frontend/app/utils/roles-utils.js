import { capitalize } from '@ember/string';
import { get, set } from '@ember/object';
import { MODULES, PLAYGOD_ADMIN_PRIVILEGE } from 'freshservice/constants/admin/roles/common';
import { PERMISSIONS } from 'freshservice/constants/admin/roles/permissions';
import { postProcessPermissions } from 'freshservice/constants/admin/roles/strategies/post-process-permissions';
import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObjectWithFunctions, isObjectEmpty } from 'freshservice/utils/common';

// aside menu (modules links) based on feature/flag check
const getModules = (type, currentAccount) => {
	const validModulesArray = [];
	MODULES[type].forEach(({ name, feature, flag, account_attrs }) => {
		let valid = true;
		if (feature) {
			valid = valid && currentAccount.hasFeature(feature);
		}
		if (flag) {
			valid = valid && currentAccount.hasTempFeature(flag);
		}
		if (account_attrs) {
			valid = valid && account_attrs.every(attr => currentAccount[attr]);
		}
		if (valid) validModulesArray.push(name);
	});

	return validModulesArray;
};

const getFreddyModule = (modules, currentAccount) => {
    const freddyModuleName = 'freddy_ai';
    /**
     * When user does not have freddy features And account has freddy insights feature
     * We have to show the freddy AI module with freddy insights permission.
     * So adding the module name to the modules array.
     * This is to show the freddy AI module in the left navigation bar.
     */
    if(!modules.includes(freddyModuleName) && currentAccount.hasFreddyConfig('freddy_insights_feature')) {
        modules.push(freddyModuleName);
    }
	return modules;
}


// get field permission
const _getFieldPrivilege = (field) => field.privilege && field.privilege !== '0' ? field.privilege : field.id;

// prepare permissions data (feature check, set input attributes, class/level)
const _preparePermission = (permissions, currentAccount, disabled, module, level, parentId, extraParams) => {
	let { model } = extraParams;
	if (permissions) {
		permissions.reduceRight(function(acc, permission, index) {
			let valid = true;
			if (permission.feature || permission.temp_feature) {
				valid = currentAccount.hasFeature(permission.feature) || currentAccount.hasTempFeature(permission.temp_feature);
			}
			if (permission.exclude_for_feature) {
				if (currentAccount.hasFeature(permission.exclude_for_feature)) valid = false;
			}
			if (permission.exclude_for_temp_feature && currentAccount.hasTempFeature(permission.exclude_for_temp_feature)) {
				valid = false;
			}
			if (permission.validate && !permission.validate({ currentAccount, model })) {
				valid = false;
			}
			if (permission.exclude_for_cloud_types && permission.exclude_for_cloud_types.includes(currentAccount.cloudType?.name)) {
				valid = false;
			}
			if (valid) {
				if (permission.privilege) {
					if (permission.privilege === '0') {
						permission['name'] = `privileges.${permission.id}_0`;
					} else {
						permission['name'] = `privileges.${permission.privilege}`;
					}
				} else {
					permission['name'] = `privileges.${permission.id}`;
				}
				permission['disabled'] = permission.independent_privilege ? false : ((permission.dependent_parent?.length > 0) || disabled);
				permission['label'] = `fs.roles.privileges.${permission.label || permission.id}`;
				permission['level'] = `@level-${module}-${level}${index}@`;
				if (permission.dom_type === 'radio_button') {
					permission['name'] = `privileges.${parentId}_radio`;
					permission['options'] = [{
						id: _getFieldPrivilege(permission),
						label: permission.label
					}];
				}
				_preparePermission(permission.children, currentAccount, true, module, `${level}${index}.children.`, permission.id, extraParams);
			} else {
				permission['dom_type'] = 'invalid';
			}
	    }, []);
	}
};

// permissions to display in form based on modules prepared
const getPermissions = (type, modules, currentAccount, intl, extraParams) => {
	// DEEP CLONING OBJECT TO PREVENT CONSTANT VARIABLE MUTATION
	let PERMISSIONS_CLONE = deepCloneNestedObjectWithFunctions(PERMISSIONS);

	if (!PERMISSIONS_CLONE[`${type}_permissions`]) {
		PERMISSIONS_CLONE[`${type}_permissions`] = [];
		modules.forEach(module => {
			if (PERMISSIONS_CLONE[module].conditionalPermissions) {
				PERMISSIONS_CLONE[module].conditionalPermissions(PERMISSIONS_CLONE[module], currentAccount, getIndexOfPermission);
				if(currentAccount.mode) {
					postProcessPermissions[currentAccount.mode][module]?.(PERMISSIONS_CLONE[module], currentAccount);
				}
				delete PERMISSIONS_CLONE[module].conditionalPermissions;
			}
			_preparePermission(PERMISSIONS_CLONE[module].children, currentAccount, false, module, 'children.', module, extraParams);
			translatePaths(PERMISSIONS_CLONE[module], intl);
			PERMISSIONS_CLONE[module]['name'] = PERMISSIONS_CLONE[module].id;
			PERMISSIONS_CLONE[`${type}_permissions`].push(PERMISSIONS_CLONE[module]);
			delete PERMISSIONS_CLONE[module];
		});
	}
	return PERMISSIONS_CLONE[`${type}_permissions`];
};

const getIndexOfPermission = (permission, id) => {
	// THIS METHOD WILL RETURN INDEX VALUE OF ID IF FOUND
	// WILL RETURN -1 IF NOT FOUND OR IF PERMISSION IS NOT AN AARAY
	return Array.isArray(permission) ? permission.findIndex(element => element.id === id) : -1;
}

// generic API error handler
const handleException = ({errors, fallbackLocaleKey, flashMessages, intl, handleMessage}) => {
	if (errors.length) {
		let message = errors[0].message || errors[0].detail?.message;
		if (message) {
			const fieldName = errors[0].detail?.field;
			if (fieldName && handleMessage && handleMessage.includes(fieldName)
				&& !message.toLowerCase().includes(fieldName)) {
				message = `${capitalize(fieldName.split('_').join(' '))} ${message}`;
			}
			flashMessages.danger(message);
		}
		else if (errors[0].status === '500') {
			flashMessages.danger(intl.t('fs.errors.something_went_wrong'));
		}
		else if (errors[0].status === '403') {
			flashMessages.warning(intl.t('fs.errors.not_allowed'));
		}
	} else {
		flashMessages.danger(intl.t(fallbackLocaleKey));
	}
};

// return radio input selected state
const _isRadioChoiceAlreadySelected = (seletedFields, siblings) => {
	for (let i = 0; i < (siblings || []).length; i++) {
		if (seletedFields.includes(_getFieldPrivilege(siblings[i]))) {
			return true;
		}
	}
	return false;
};

// update initial seletedFields array to include parent field (of privilege 0), radio with 'default_on_select' class if no sibling is already selected
const _updateSelectedFields = (field, seletedFields) => {
	const fieldPrivilege = _getFieldPrivilege(field);
	let childPrivilege;
	(field.children || []).forEach(child => {
		if (!child.independent_privilege) {
			childPrivilege = _getFieldPrivilege(child);
			if (seletedFields.includes(childPrivilege)) {
				if (field.dom_type && !seletedFields.includes(fieldPrivilege)) {
					seletedFields.push(fieldPrivilege);
				}
			} else if (child.class === 'default_on_select' && seletedFields.includes(fieldPrivilege) &&
				!_isRadioChoiceAlreadySelected(seletedFields, field.children)) {
				seletedFields.push(childPrivilege);
			}
			_updateSelectedFields(child, seletedFields);
		}
	});
};

// set model based on dom_type and selected privilege key (id OR privilege)
const _setFieldState = (field, model, value) => {
	if (field.dom_type === 'check_box') {
		set(model, field.name, true);
	} else if (field.dom_type === 'radio_button') {
		set(model, field.name, value);
	}
	setHiddenFields(field, model, true);
	set(field, 'disabled', false);
};

// based on prepared seletedFields - set fields editable states, AND set model data
const _updateFieldsEditableState = (privilege, seletedFields, model, readOnly, enableDependent, currentAccount) => {
	if (privilege.children) {
		privilege.children.forEach(field => {
			let _enableDependent = false;
			const invalidField = privilege.dom_type === 'invalid';
			if (invalidField) {
				return;
			}
			// check if any of the dependent parents from other module are enabled - start
			if (field.dependent_parent && field.dependent_parent.length > 0) {
				const isDependentParentEnabled = field.dependent_parent.some((dp) =>
					seletedFields.includes(dp)
				);
				if (isDependentParentEnabled) {
					set(field, 'disabled', false);
					set(field, 'warning_banner', false);
					// Also update warning_banner on the parent module if present
					if (privilege) {
						set(privilege, 'warning_banner', false);
					}
				}
			}
			// check if any of the dependent parents from other module are enabled - end
			switch (true) {
				case seletedFields.includes(field.id):
					_setFieldState(field, model, field.id);
					_enableDependent = true;
					break;

				case seletedFields.includes(field.privilege):
					_setFieldState(field, model, field.privilege);
					_enableDependent = true;
					break;

				case enableDependent:
					set(field, 'disabled', false);
					break;
			}

			if (readOnly) set(field, 'disabled', true);
			_updateFieldsEditableState(field, seletedFields, model, readOnly, _enableDependent, currentAccount);
		});
	}
};

// Initial preparation to render form based on existing model data
const prepareFormData = (modulePrivileges, seletedFields, model, readOnly, currentAccount) => {
	// special handling of play god permission (exclude admin privilges from form state changes if playgod)
	if (model.class === 'admin-role' && seletedFields.includes(PLAYGOD_ADMIN_PRIVILEGE)) {
		const adminTaskFormPrivileges = [];
		_setPermissions(modulePrivileges[0].children[1], adminTaskFormPrivileges)
		seletedFields = seletedFields.filter(permission => adminTaskFormPrivileges.includes(permission));
	}
	modulePrivileges.forEach(privilege => {
		_updateSelectedFields(privilege, seletedFields);
	});
	modulePrivileges.forEach(privilege => {
		_updateFieldsEditableState(privilege, seletedFields, model, readOnly, false, currentAccount);
	});
};

// update model and set field,respective children editable states
const updateFieldState = (model, field, disabled) => {
	if (field.children) {
		field.children.forEach(child => {
			if (child.name) {
				if (child.independent_privilege) {
					disabled = false;
				}
				if (disabled) {
					if (get(model, child.name)) set(model, child.name, null);
				} else if (child.class === 'default_on_select') {
					document.querySelector(`[value="${child.options[0].id}"]`).checked = true;
					set(model, child.name, child.options[0].id);
				}
				set(child, 'disabled', disabled);
				updateFieldState(model, child, true);
			}
		});
	}
};

// prepare model privileges from form fields data
const _derivePrivileges = (formPrivilegesData, privileges = []) => {
	for(var key in formPrivilegesData) {
		if (!key.includes('0')) {
			if (formPrivilegesData[key] === true) {
				privileges.push(key);
			} else if (typeof formPrivilegesData[key] === 'string') {
				privileges.push(formPrivilegesData[key]);
			}
		}
	}
	return privileges;
};

const _setPermissions = (privilege, permissions) => {
	if (privilege.children) {
		if (privilege.dom_type === 'radio_button') {
			permissions.push(privilege.privilege || privilege.id);
		}
		privilege.children.forEach(child => {
			permissions.push(child.privilege || child.id);
			_setPermissions(child, permissions)
		});
	}
};

// set model privileges
const setModelPrivileges = (model, isPlayGod) => {
	if (isObjectEmpty(get(model, 'privileges'))) {
		set(model, 'privileges', []);
	} else {
		const permissions = _derivePrivileges(model.privileges);
		// special handling of play god permission (add all admin privilges to the payload)
		if (isPlayGod) {
			_setPermissions(isPlayGod, permissions);
		}
		set(model, 'privileges', permissions);
	}
};

// find privilege at any level based on the field class
const fetchPrivilegeByLevel = (level, privileges, dependentLevel) => {
	if (!dependentLevel) level = level.match(/@level-(.*)@/);
	if (level) {
		level = level[1].split('-');
		const parent = privileges.find(privilege => privilege.id === level[0]);
		return { level, parent, child: parent && get(parent, level[1]) };
	}
	return { level };
};

// Introduced hidden field type to handle the hidden field scenarios in legacy. In the parent we have to mention
// if we have any child hidden fields with { has_hidden: true }. Please refer mi_promote privilege.
const setHiddenFields = (field, model, value) => {
	if(field.has_hidden) {
		field.children?.forEach(child => {
			if(child.dom_type === 'hidden') {
				set(model, `privileges.${child.id}`, value);
			}
		})
	}
};

export {
	getModules,
	getPermissions,
	handleException,
	prepareFormData,
	updateFieldState,
	setModelPrivileges,
	fetchPrivilegeByLevel,
	setHiddenFields,
	getFreddyModule
};

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set, get } from '@ember/object';
import { inject as service } from '@ember/service';
import { htmlSafe } from '@ember/template';
import { task } from 'ember-concurrency';
import {
	getModules,
	getPermissions,
	handleException,
	prepareFormData,
	updateFieldState,
	fetchPrivilegeByLevel,
	setHiddenFields,
	getFreddyModule
} from 'freshservice/utils/roles-utils';

import { PLAYGOD_ADMIN_PRIVILEGE, PLAYGOD_ADMIN_PRIVILEGE_FIELD_NAME } from 'freshservice/constants/admin/roles/common';
import { getStickyTopOffset } from 'freshservice/utils/common';

const PAGE_NEW = 'new';

export default class FormComponent extends Component {
	@service intl;
	@service fetch;
	@service currentAccount;
	@service router;
	@service flashMessages;
	
	/**
	 * After get all the module based on the flag and account attributes
	 * we need to get the freddy module based on the separate freddy insights feature
	 */
	modules = getFreddyModule(getModules(this.type, this.currentAccount), this.currentAccount);

	extraParams = { 
		model: this.args.model
	};

	modulePrivileges = getPermissions(this.type, this.modules, this.currentAccount, this.intl, this.extraParams);

	@tracked activeTab = this.modules[0];
	@tracked dependentPrivilege = { showPrompt: false };
	@tracked showInfoMap = {};
    @tracked isSubmitButtonDisabled = true;
	
	constructor() {
		super(...arguments);

		this.checkedBefore = new Set();
		let selectedPrivileges = [];
		if (this.modelSchema.privileges?.length) {
			selectedPrivileges = [...this.modelSchema.privileges];
		}
		this.selectedPrivileges= selectedPrivileges;
		set(this.modelSchema, 'privileges', {});		
		if (this.page !== PAGE_NEW) {
			// update privileges selected and editable status (to render form)
			prepareFormData(this.modulePrivileges, selectedPrivileges, this.modelSchema, this.args.readOnly, this.currentAccount);
			this.isSubmitButtonDisabled = this.isRoleEmpty();
		}
	}

	hasEnabledManageCheckbox(node, isUnchecked) {
		if (!isUnchecked || !node?.id?.includes("analytics") ) {
			this.checkedBefore.add(node.id);
			return {isEnabled: false};
		}
		if (isUnchecked && this.isManageAnalytics(node))  {
			const wasPreviouslyChecked = this.checkedBefore.has(node.id) || this.selectedPrivileges.includes(node.id);
			if(wasPreviouslyChecked){
				this.checkedBefore.delete(node.id);
				return { childName: node.name, isEnabled: true };
			}
		}	
		if (Array.isArray(node?.children)) {
			for (const child of node.children) {
				const result = this.hasEnabledManageCheckbox(child, isUnchecked);
				if (result) {
					return result; 
				}
			}
		}		
	}	

	isManageAnalytics(node) {
		return node?.id?.includes('manage') && node?.id?.includes('analytics');
	}

	get modelSchema() {
		return this.args.model;
	}

	get page() {
		return this.args.page;
	}

	get type() {
		return this.args.type;
	}

	get isSandboxAccount(){
		return this.currentAccount.accountData.sandbox_account || this.currentAccount.accountData.im_sandbox;
	}

	get freddyCopilotLicenseCountText() {
		if (this.currentAccount.freddyCopilotLicenseCount == this.currentAccount.freddyCopilotUsedLicenseCount) {
			return htmlSafe(this.intl.t('fs.roles.group_permission_msg.freddy_ai_all_used_licenses', {
					total_license_count: this.currentAccount.freddyCopilotLicenseCount,
					subscription_url: this.currentAccount.subscription.subscription_url
				}));
		}
		return htmlSafe(this.intl.t('fs.roles.group_permission_msg.freddy_ai_used_licenses', {
			used_license_count: this.currentAccount.freddyCopilotUsedLicenseCount, total_license_count: this.currentAccount.freddyCopilotLicenseCount,
			subscription_url: this.currentAccount.subscription.subscription_url
		}));
	}

	get stickyTop() {
		return getStickyTopOffset(128);
	}

	/**
	 * Determines if submit button should be disabled
	 * Disabled when:
	 * - Form is in readOnly mode
	 * - No privileges are selected (all values are falsy)
	 * @returns {Boolean} true to disable submit button
	 */
	isRoleEmpty() {		
		const privileges = this.modelSchema.privileges;
		
		// Disable if privileges object doesn't exist or is not an object
		if (!privileges || typeof privileges !== 'object') {
			return  true;
		}
		
		// Check if at least one privilege is selected (has truthy value)
		for (let key in privileges) {
			const value = privileges[key];
			// Check for truthy values (true for checkboxes, non-empty strings for radio buttons)
			if (value === true || (typeof value === 'string' && value !== '')) {
				return  false; // At least one privilege selected, enable submit
			}
		}
		
		// No privileges selected, disable submit
		return  true;
	}

	/**
	 * As a part of insights role friction, we are enabling the freddy insights privilege
	 * when the view ticket report is checked.
	 */
	setFreddyToggleFromReport(property, modelSchema, value) {
		
		/**
		 * This is to ensure that the user has the new freddy insights feature enabled	
		 * before enabling the freddy insights privilege
		 */
		if(property === 'privileges.analytics_view_tickets' && this.currentAccount.hasFreddyConfig('freddy_insights_feature')) {			
			const freddyAccessPrivilege = 'privileges.ai_freddy_insights';
			set(modelSchema, freddyAccessPrivilege, value);
		}

	}

	@action
	update(model, property, value) {
		if (property.includes('privileges')) {
			// radio input
			if (typeof value === 'string') {
				const fields = document.querySelectorAll(`[formserv-field-name="${property}"]`);
				fields.forEach(field => {
					const { level, child } = fetchPrivilegeByLevel(field.className, this.modulePrivileges);
					if (level) {
						const disabled = !field.querySelector(`[value="${value}"]`);
						updateFieldState(this.modelSchema, child, disabled);
					}
				});
			// checkbox input (could have dependent child - example, "alert")
			} else {
				const levelClass = document.querySelector(`[formserv-field-name="${property}"]`).className;
				const { child: privilege } = fetchPrivilegeByLevel(levelClass, this.modulePrivileges);
				if (privilege.dependent_childs) {
					// enable dependent module fields & hide warning banner
					if (value) {
						updateFieldState(this.modelSchema, privilege, value === false);
						privilege.dependent_childs.forEach(child => {
							const { parent: childModule, child: dependentChild } = fetchPrivilegeByLevel(child.level, this.modulePrivileges, 'dependentLevel');
							if (childModule) {
								if (dependentChild.dependent_parent.includes(privilege.id) && dependentChild.disabled) {
									set(childModule, 'warning_banner', false);
									set(dependentChild, 'disabled', false);
								}
							}
						});
					// disable dependent module fields & show warning banner
					} else {
						let dependentChild;
						for (let i = 0; i < privilege.dependent_childs.length; i++) {
							const child = privilege.dependent_childs[i];
							if (get(this.modelSchema, child.name)) {
								dependentChild = child;
								break;
							} else {
								const { parent: childModule, child: dependentChild } = fetchPrivilegeByLevel(child.level, this.modulePrivileges, 'dependentLevel');
								if (childModule) {
									if (dependentChild.dependent_parent.includes(privilege.id) && !dependentChild.disabled) {
										set(childModule, 'warning_banner', true);
										set(dependentChild, 'disabled', true);
										updateFieldState(this.modelSchema, dependentChild, true);
									}
								}
							}
						}
						if (dependentChild) {
							this.dependentPrivilege = {
								showPrompt: true,
								message: dependentChild.alert,
								privilege,
								dependentChild,
							}
						} else {
							updateFieldState(this.modelSchema, privilege, value === false);
						}
					}
				} else {
					if(this.currentAccount.hasTempFeature('er_report_manage_access')){
						const isManageProperty = this.isManageAnalytics(privilege);
						const isUnchecked = !value;
						const hasNestedManageCheckbox = this.hasEnabledManageCheckbox(privilege,isUnchecked);
						if(hasNestedManageCheckbox?.isEnabled){
							this.showInfoMap = {...this.showInfoMap,[hasNestedManageCheckbox.childName]: true};
						} else{
						this.showInfoMap = {...this.showInfoMap,[privilege.name]: isUnchecked && isManageProperty};
						} 
					}	
					updateFieldState(this.modelSchema, privilege, value === false);
					this.setFreddyToggleFromReport(property, this.modelSchema, value);
					
				}
				setHiddenFields(privilege, this.modelSchema, value);
			}
		}
		set(this.modelSchema, property, value);
		if (property.includes('privileges')) {
			this.isSubmitButtonDisabled = this.isRoleEmpty();
		}
	}

	@task(function* () {
		const { validations } = yield this.modelSchema.validate();
		
		if (this.currentAccount.hasTempFeature('er_restrict_empty_role') && (this.isRoleEmpty() || this.args.readOnly)) {
			return;
		}

		if (!validations.isValid) {
			// using this scroll combination - to overcome the nested scrollbars related issue
			document.querySelector('[name="role[name]"]').scrollIntoView();
			window.scrollTo({ top: 0, behavior: 'smooth' });
		} else if (this.modelSchema.hasDirtyAttributes) {
			// special handling of play god permission
			const handlePlayGod = this.modelSchema.class === 'admin-role' && this.modelSchema.privileges[PLAYGOD_ADMIN_PRIVILEGE_FIELD_NAME] === PLAYGOD_ADMIN_PRIVILEGE;
			this.modelSchema['handlePlayGod'] = handlePlayGod && this.modulePrivileges[0].children[0];
			yield this.modelSchema.save()
				.then(response => {
					const translationKey = (this.page === 'edit') ? 'edit_role_success' : 'new_role_success';
					this.flashMessages.success(this.intl.t(`fs.roles.${translationKey}`, { name: response.name }));
					this.router.transitionTo('admin.roles.index', {queryParams: { type: this.type }});
				})
				.catch(e => {
					handleException({
						errors: e.errors,
						fallbackLocaleKey: 'fs.errors.something_went_wrong',
						flashMessages: this.flashMessages,
						intl: this.intl,
						handleMessage: ['name']
					});
				});
		}
	}).drop() 
	createRole;

	@action
	cancelForm() {
		this.router.transitionTo('admin.roles.index', {queryParams: { type: this.type }});
	}

	// remove dependent fields selected values & show banner
	@action
	updateDependentPrivilege() {
		set(this.dependentPrivilege, 'showPrompt', false);
		set(this.modelSchema, this.dependentPrivilege.privilege.id, false);
		const { parent: dependentChildModule, child: dependentChild } = fetchPrivilegeByLevel(this.dependentPrivilege.dependentChild.level, this.modulePrivileges, 'dependentLevel');
		if (dependentChildModule) {
			set(dependentChildModule, 'warning_banner', true);
			set(this.modelSchema, dependentChild.name, false);
			updateFieldState(this.modelSchema, dependentChild, true);
			set(dependentChild, 'disabled', true);
		}
		updateFieldState(this.modelSchema, this.dependentPrivilege.privilege, true);
		this.isSubmitButtonDisabled = this.isRoleEmpty();
	}

	// retain dependent fields selected values (do nothing with the current field change)
	@action
	retainExistingPrivilege() {
		set(this.dependentPrivilege, 'showPrompt', false);
		document.querySelector(`[formserv-field-name="${this.dependentPrivilege.privilege.name}"] input`).checked = true;
	}

	/**
	 * Submit uses CSS-only “disabled” for tooltip because it should show tooltip when disabled; 
	 * Enter still triggers implicit submit. preventDefault on keydown stops this implicit submit.
	 */
	@action
	preventEnterImplicitSubmitWhenDisabled(event) {
		if (event.key !== 'Enter' || event.defaultPrevented) {
			return;
		}
		
		if (!this.currentAccount.hasTempFeature('er_restrict_empty_role')) {
			return;
		}
		if (this.args.readOnly || this.isRoleEmpty()) {
			event.preventDefault();
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.modelSchema.rollbackAttributes();
	}
}

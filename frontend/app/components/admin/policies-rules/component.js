import Component from '@glimmer/component';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { inject as service } from '@ember/service';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

const VISIBILITY = {
	global_only: 1,
	local_only: 2
}

export default class PoliciesRulesComponent extends Component {
	@service currentUser;
	@service currentAccount;
	@service workspaces;

	wsPrefix = workspaceUrlPrefix();
	policiesList = [
		{
			key: 'sla_ola',
			url: `/${this.wsPrefix}admin/sla_policies`,
			privilege: this.hasPrivilege('manage_business_calendars_and_sla_policies'),
			visible: true,
			iconClass: 'sla-ola'
		},
		{
			key: 'xla_policies',
			url: `/b/${this.wsPrefix}admin/policies-rules/xla-policies`,
			privilege: this.hasPrivilege('manage_business_calendars_and_sla_policies'),
			visible: this.currentAccount.hasTempFeature('itsm_ticket_xla_policy'),
			newPill: true,
			iconClass: 'xla-policies'
		},
		{
			key: 'business_hours',
			url: `/${this.wsPrefix}admin/business_calendars`,
			privilege: this.hasPrivilege('manage_business_calendars_and_sla_policies') && this.currentAccount.hasFeature('business_hours'),
			visible: true,
			iconClass: 'business-hours'
		},
		{
			key: 'business_rules',
			url: `/${this.wsPrefix}admin/business_rules`,
			privilege: this.hasPrivilege("manage_dispatch_rules") && this.currentAccount.hasFeature('business_rules'),
			visible: true,
			iconClass: 'business-rules'
		},
		{
			key: 'supervisor_rules',
			url: `/${this.wsPrefix}admin/supervisor_rules`,
			privilege: this.hasPrivilege("manage_supervisor_rules"),
			visible: true,
			iconClass: 'supervisor-rules'
		},
		{
			key: 'closure_rules',
			url: `/${this.wsPrefix}admin/closure_rules`,
			privilege: this.hasPrivilege("manage_closure_rules"),
			visible: this.visibleModule(VISIBILITY.local_only),
			iconClass: 'closure-rules'
		},
		{
			key: 'ticket_assignment_policies',
			url: `/${this.wsPrefix}a/admin/policies-rules/ticket-assignment-policy`,
			privilege: this.currentAccount.hasFeature('route_iq') && this.hasPrivilege("view_assignment_policies"),
			visible: this.visibleModule(VISIBILITY.local_only),
			newPill: true,
			iconClass: 'ticket-assignment-policies'
		}
	];

	hasPrivilege(privilege) {
		return this.currentUser.privileges.indexOf(privilege) > -1;
	}

	get isGlobalWs() {
		return this.currentAccount.currentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID;
	}

	visibleModule(visibility) {
		if(this.currentAccount.isSingleWsMode) return true;
		return visibility === (this.isGlobalWs ? VISIBILITY.global_only : VISIBILITY.local_only);
	}
}

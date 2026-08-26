const CHANGE = {
	id: "changes",
	children: [{
		dom_type: "check_box",
		id: "view_changes",
		class: "nested",
		children: [{
				dom_type: "check_box",
				id: "create_changes"
			},
			{
				dom_type: "check_box",
				id: "edit_changes"
			},
			{
				dom_type: 'check_box',
				id: 'move_changes',
				validate: ({ currentAccount }) => { // additional validation beyond temp_feature, and feature checks
					if (!currentAccount.hasMoreThanOneWorkspace || currentAccount.hasFeature('msp_plugin')) {
						return false;
					}
					return true;
				}
			},
			{
				dom_type: "check_box",
				id: "delete_changes"
			},
			{ dom_type: 'check_box', id: 'cr_survey_ask_expert', validate: ({ currentAccount }) => currentAccount.hasTempFeature('itsm_change_risk_mgmt') && currentAccount.hasTempFeature('itsm_change_risk_survey') },
			{ dom_type: 'check_box', id: 'cr_survey_fill_for_others', validate: ({ currentAccount }) => currentAccount.hasTempFeature('itsm_change_risk_mgmt') && currentAccount.hasTempFeature('itsm_change_risk_survey') },
			{ dom_type: 'check_box', id: 'cr_survey_manage_settings', validate: ({ currentAccount }) => currentAccount.hasTempFeature('itsm_change_risk_mgmt') && currentAccount.hasTempFeature('itsm_change_risk_survey') },
			{ dom_type: 'check_box', id: 'cr_survey_cancel_requested', validate: ({ currentAccount }) => currentAccount.hasTempFeature('itsm_change_risk_mgmt') && currentAccount.hasTempFeature('itsm_change_risk_survey') },
			{ dom_type: 'check_box', id: 'cr_survey_retrigger', validate: ({ currentAccount }) => currentAccount.hasTempFeature('itsm_change_risk_mgmt') && currentAccount.hasTempFeature('itsm_change_risk_survey') }
		]
	}],
	conditionalPermissions: (permission, account) => {
		let manageChangeTasks = {
			dom_type: 'check_box',
			id: 'manage_change_tasks',
			class: 'nested',
			children: [{
					dom_type: 'check_box',
					id: 'reorder_change_tasks'
				},
				{
					dom_type: 'check_box',
					id: 'edit_change_tasks_dependency'
				}
			]
		};
		const childrenToAdd = [
			manageChangeTasks,
			{
				dom_type: 'check_box',
				id:'upsert_change_status_page_maintenances',
				feature: 'status_page',
				has_hidden: false,
				class: 'nested',
				children: [{
					dom_type: 'check_box',
					id: 'delete_change_status_page_maintenances',
				}],
			}
		];
	  permission.children[0].children.push(...childrenToAdd);

		if (account.hasTempFeature('parallel_approvals')) {
			permission.children[0].children.find(item => item.id == 'edit_changes').children = [{
				dom_type: 'check_box',
				id: 'edit_change_approval_groups',
				children: [{
					dom_type: 'check_box',
					id: 'cancel_change_approvals'
				}]
			},
			{
				dom_type: 'check_box',
				id: 'edit_change_approval_chains'
			}];
		}
	}
};

export {
	CHANGE
}

const RELEASE = {
	id: "releases",
	children: [{
		dom_type: "check_box",
		id: "view_releases",
		class: "nested",
		children: [{
				dom_type: "check_box",
				id: "create_releases"
			},
			{
				dom_type: "check_box",
				id: "edit_releases"
			},
			{
				dom_type: 'check_box',
				id: 'move_releases',
				validate: ({ currentAccount }) => { // additional validation beyond temp_feature, and feature checks
					if (!currentAccount.hasMoreThanOneWorkspace || currentAccount.hasFeature('msp_plugin')) {
						return false;
					}
					return true;
				}
			},
			{
				dom_type: "check_box",
				id: "delete_releases"
			}
		]
	}],
	conditionalPermissions: (permission, account) => {
		let manageReleaseTasks = {
			dom_type: 'check_box',
			id: 'manage_release_tasks'
		};
		manageReleaseTasks.class = 'nested';
		manageReleaseTasks.children = [{
			dom_type: 'check_box',
			id: 'reorder_release_tasks'
		},
		{
			dom_type: 'check_box',
			id: 'edit_release_tasks_dependency'
		}];
		permission.children[0].children.push(manageReleaseTasks);
	}
};

export {
	RELEASE
}

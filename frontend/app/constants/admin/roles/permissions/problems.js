const PROBLEM = {
	id: "problems",
	children: [{
		dom_type: "check_box",
		id: "view_problems",
		class: "nested",
		children: [{
				dom_type: "check_box",
				id: "create_problems"
			},
			{
				dom_type: "check_box",
				id: "edit_problems"
			},
			{
				dom_type: 'check_box',
				id: 'move_problems',
				validate: ({ currentAccount }) => { // additional validation beyond temp_feature, and feature checks
					if (!currentAccount.hasMoreThanOneWorkspace || currentAccount.hasFeature('msp_plugin')) {
						return false;
					}
					return true;
				}
			},
			{
				dom_type: "check_box",
				id: "delete_problems"
			}
		]
	}],
	conditionalPermissions: (permission, account) => {
		let manageProblemTasks = {
			dom_type: 'check_box',
			id: 'manage_problem_tasks'
		};
		manageProblemTasks.class = 'nested';
		manageProblemTasks.children = [{
			dom_type: 'check_box',
			id: 'reorder_problem_tasks'
		},
		{
			dom_type: 'check_box',
			id: 'edit_problem_tasks_dependency'
		}];
		permission.children[0].children.push(manageProblemTasks);
	}
};

export {
	PROBLEM
}

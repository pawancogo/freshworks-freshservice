const SOLUTION = {
	id: "solutions",
	children: [{
		dom_type: "check_box",
		id: "view_solutions",
		class: "nested",
		info_message: true,
		children: [{
				dom_type: "check_box",
				id: "publish_solution"
			},
			{
				dom_type: "check_box",
				id: "delete_solution"
			}
		]
	}],
	conditionalPermissions: (permission, account) => {
		if (account.isSAGeneratorEnabled) {
			permission.children[0].children.push({
			  dom_type: 'check_box',
			  id: 'solution_article_generator'
		  });
		}
		if (account.hasTempFeature('mee_article_templates')) {
			permission.children[0].children.push({
				dom_type: 'check_box',
				id: 'publish_article_template'
			});
			permission.children[0].children.push({
				dom_type: 'check_box',
				id: 'delete_article_template'
			});
		}
	}
};

export {
	SOLUTION
}

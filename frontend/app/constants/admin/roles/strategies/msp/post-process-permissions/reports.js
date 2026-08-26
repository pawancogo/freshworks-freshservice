const postProcessReportsConditionalPermissions = (modulePermission) => {

	const mspExcludedPrivileges = [
		'analytics_view_tasks',
		'analytics_view_survey_responses'
	];

	modulePermission.children = modulePermission.children.filter(entry => {
		return !mspExcludedPrivileges.includes(entry.id)
	});
}

export {
	postProcessReportsConditionalPermissions
};
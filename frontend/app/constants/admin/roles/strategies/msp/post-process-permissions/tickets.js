const postProcessTicketsConditionalPermissions = (modulePermission, account) => {
	let manageTickets = modulePermission.children.find(entry => entry.id == 'manage_tickets');

	const mspExcludedPrivileges = !account.hasTempFeature('esm_doc_list_view') ? ['generate_view_docs'] : ['view_requested_document'];

	manageTickets.children = manageTickets.children.filter(entry => {
		return !mspExcludedPrivileges.includes(entry.id)
	});
}

export {
	postProcessTicketsConditionalPermissions
};
const MODULE_CONFIG = {
	module: 'ticket',
	modulePlural: 'tickets',
	viewIdKey: 'board',
	defaultBoard: 'my_board',
	moduleViewModel: 'board',
	boardRoute: 'tickets.board.show',
	queryHashKey: 'boardQueryHash',
	selectedViewIdKey: 'selectedBoard',
	selectedFilterKey: 'kanbanTicketsSelectedFilter',
	boardAction: {
		permissions: {
			canCreateAndUpdateBoard: true //Currently no explicit permissions.
		},
		boardDeleteModal: {
			descriptionPathForMyVisibility: 'fs.kanban_board.delete_board_desc_for_me',
			descriptionPathForGroupVisibility: 'fs.kanban_board.delete_board_desc_for_group'
		}
	},
	workspacePrivilege: 'manage_tickets'
};

export {
	MODULE_CONFIG
};

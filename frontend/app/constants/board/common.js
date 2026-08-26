const VISIBILITY_INTL_MAPPING = {
	'1': 'fs.kanban_board.board_props.public_visibility',
	'2': 'fs.kanban_board.board_props.group_visibility',
	'3': 'fs.kanban_board.board_props.only_me_visibility',
	'4': 'fs.kanban_board.board_props.workspace'
};

const BOARD_MODAL_PROPERTIES = ['name', 'visibility', 'groupId'];
const MAX_COLUMN_COUNT_TO_SHOW = 99;
const BOARD_PERPAGE = 30;
const BOARD_STARTINGPAGE = 1;
const GENERIC_ERROR = 'fs.errors.something_went_wrong';
const CUSTOM_SORT_LIMIT = 300;
const BOARD_TICKETS_URL =  `%@/board-view/tickets`;
const MIN_WIP_LIMIT = '1';
const MAX_WIP_LIMIT = '99';

export {
	BOARD_MODAL_PROPERTIES,
	MAX_COLUMN_COUNT_TO_SHOW,
	BOARD_PERPAGE,
	BOARD_STARTINGPAGE,
	GENERIC_ERROR,
	VISIBILITY_INTL_MAPPING,
	CUSTOM_SORT_LIMIT,
	BOARD_TICKETS_URL,
	MIN_WIP_LIMIT,
	MAX_WIP_LIMIT
};

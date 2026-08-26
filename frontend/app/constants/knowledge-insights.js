const VIEWS = {
	ASSIGNED: 'assigned',
	UNASSIGNED: 'unassigned'
};

const INSIGHTS_TABLE_COLUMNS = [
	{
		label: 'fs.knowledge_insights.insights',
		valuePath: '',
		name: 'label',
		isSortable: false,
		headerCellClassNames: 'cell-article-header-insight',
		cellClassNames: 'cell-article-item-insight',
		cellComponent: 'module-knowledge-insights/cell-components/cue-link'
	},
	{
		label: 'fs.knowledge_insights.description',
		valuePath: '',
		name: 'summary',
		isSortable: false,
		headerCellClassNames: 'cell-article-header-description',
		cellClassNames: 'cell-article-item-description',
		cellComponent: 'module-knowledge-insights/cell-components/description'
	},
	{
		label: 'fs.knowledge_insights.mentions',
		valuePath: 'mentions_count',
		name: 'mentions_count',
		isSortable: false,
		headerCellClassNames: 'cell-article-header-mentions',
		cellClassNames: 'cell-article-item-mentions',
		cellComponent: 'module-knowledge-insights/cell-components/mentions'
	},
	{
		label: 'fs.knowledge_insights.assignee',
		name: 'Assign_to_Agent',
		field: 'responder',
		isRawObject: true,
		isSortable: false,
		headerCellClassNames: 'cell-article-header-assign-agent',
		cellClassNames: 'cell-article-item-assign-agent',
		cellComponent: 'module-itil-common/ember-table-components/requester-cell'
	},
	{
		label: 'fs.knowledge_insights.assigned_ticket',
		name: 'Assigned_Ticket',
		valuePath: 'human_display_id',
		headerCellClassNames: 'cell-article-header-assigned-ticket',
		cellClassNames: 'cell-article-item-assigned-ticket',
		cellComponent: 'module-knowledge-insights/cell-components/assigned-ticket',
		isSortable: false
	},
];

const KNOWLEDGE_INSIGHTS_ENDPOINT = 'solutions/kbase_insights/cues';
const UNASSIGNED_PATH = 'suggested';

export { VIEWS, UNASSIGNED_PATH, INSIGHTS_TABLE_COLUMNS, KNOWLEDGE_INSIGHTS_ENDPOINT };
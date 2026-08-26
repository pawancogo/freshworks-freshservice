const SUGGESTED_CUE_TABLE_COLUMNS = [
	{
		label: 'fs.solutions.insights.cues.title',
		valuePath: 'summary_text',
		sortKey: 'nodeName',
		sortable: false,
		classNames: 'cues-header',
		cellClassNames: 'cues-cell',
		cellComponent: 'module-solutions/insights/knowledge-cues/table-components/cue-link'
	},
	{
		label: 'fs.solutions.insights.cues.mentions',
		valuePath: 'mentions_count',
		sortKey: 'nodeName',
		sortable: false,
		classNames: 'mention-header',
		cellClassNames: 'mention-cell',
		cellComponent: 'module-solutions/insights/knowledge-cues/table-components/cue-mentions'
	}
];

const ASSIGNED_CUE_TABLE_COLUMNS = [
	{
		label: 'fs.solutions.insights.cues.title',
		valuePath: 'summary_text',
		sortKey: 'nodeName',
		sortable: false,
		classNames: 'cues-header',
		cellClassNames: 'cues-cell',
		cellComponent: 'module-solutions/insights/knowledge-cues/table-components/cue-link'
	},
	{
		label: 'fs.solutions.insights.cues.ticket_id',
		valuePath: 'human_display_id',
		sortKey: 'nodeName',
		sortable: false,
		classNames: 'ticket-header',
		cellClassNames: 'ticket-cell',
		cellComponent: 'module-solutions/insights/knowledge-cues/table-components/ticket-link'
    },
    {
		label: 'fs.solutions.insights.cues.assigned_to',
		valuePath: 'responder_name',
		sortKey: 'nodeName',
		sortable: false,
		classNames: 'agent-header',
		cellClassNames: 'agent-cell',
		cellComponent: 'module-solutions/insights/knowledge-cues/table-components/cue-text'
    },
    {
		label: 'fs.solutions.insights.cues.status',
		valuePath: 'status_name',
		sortKey: 'nodeName',
		sortable: false,
		classNames: 'status-header',
		cellClassNames: 'status-cell',
		cellComponent: 'module-solutions/insights/knowledge-cues/table-components/cue-text'
	}
];

const CUE_TICKET_TABLE_COLUMNS = [
    {
        label         : 'fs.solutions.insights.cues.header.subject',
        valuePath     : 'subject',
        hidden        : false,
        sortable      : false,
        cellComponent : 'module-solutions/light-table-components/link'
    },{
        label         : 'fs.solutions.insights.cues.header.agent',
        valuePath     : 'responder_name',
        hidden        : false,
        sortable      : false
    },{
        label         : 'fs.solutions.insights.cues.header.group',
        valuePath     : 'group_name',
        hidden        : false,
        sortable      : false
    },{
        label         : 'fs.solutions.insights.cues.header.created_on',
        valuePath     : 'created_at',
        hidden        : false,
        sortable      : false,
        cellComponent : 'module-solutions/light-table-components/date-field'
    },
]

const CUE_TICKETS_TABLE_API = 'solutions/kbase_insights/cues';

const CUE_TICKETS_LIMIT = 5;

export { 
    SUGGESTED_CUE_TABLE_COLUMNS, 
    ASSIGNED_CUE_TABLE_COLUMNS, 
    CUE_TICKET_TABLE_COLUMNS,
	CUE_TICKETS_TABLE_API,
	CUE_TICKETS_LIMIT
}

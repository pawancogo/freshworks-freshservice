const AGENT_SEARCH_TERMS = ['name', 'email'];
const GROUP_SEARCH_TERMS = ['name'];

const SEARCH_DEBOUNCE = 300;

const TABS = [
	{
		id: 'agentGroups',
		labelKey: 'fs.common.groups',
		methods: {
			options: 'getAgentGroupsOptions',
			search: 'searchAgentGroups',
			filter: 'filterAgentGroups'
		}
	},
	{
		id: 'users',
		labelKey: 'fs.common.Users',
		dependentModules: ['agents', 'requesters']
	},
	{
		id: 'agents',
		labelKey: 'fs.common.agents',
		methods: {
			options: 'getAgentsOptions',
			search: 'searchAgents',
			filter: 'filterAgents'
		}
	},
	{
		id: 'requesters',
		labelKey: 'fs.common.requesters',
		methods: {
			options: 'getRequestersOptions',
			search: 'searchRequesters',
			filter: 'filterRequesters'
		}
	},
];

export { TABS, AGENT_SEARCH_TERMS, GROUP_SEARCH_TERMS, SEARCH_DEBOUNCE };

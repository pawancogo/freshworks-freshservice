const API_METHOD_TYPES = {
	'get': 'get',
	'post': 'post',
	'put': 'put',
	'delete': 'delete',
	'patch': 'patch'
};


const TIME_ENTRY_ACTIONS = {
	add: 'add',
	edit: 'edit',
	delete: 'delete',
	toggle: 'toggle',

};

const TIMESHEET_APPS = {
	freshbooks: {
		name: 'FreshBooks',
		component: 'app-components/native-integrations/time-entry-apps/freshbooks',
		imagePath: '/a/assets/images/integrated-apps/time-entry-apps/freshbooks.svg'
	},
	quickbooks: {
		name: 'QuickBooks',
		component: 'app-components/native-integrations/time-entry-apps/quickbooks',
		imagePath: '/a/assets/images/integrated-apps/time-entry-apps/quickbooks.svg'
	}, 
	harvest: {
		name: 'Harvest',
		component: 'app-components/native-integrations/time-entry-apps/harvest',
		imagePath: '/a/assets/images/integrated-apps/time-entry-apps/harvest.svg'
	},
	workflow_max: {
		name: 'WorkFlow Max',
		component: 'app-components/native-integrations/time-entry-apps/workflow',
		imagePath: '/a/assets/images/integrated-apps/time-entry-apps/workflow.svg'
	}

}

const INTEGRATABLE_TYPE = 'timesheet';

export {
	TIME_ENTRY_ACTIONS,
	API_METHOD_TYPES,
	TIMESHEET_APPS,
	INTEGRATABLE_TYPE
};
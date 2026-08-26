const IFRAME_EVENTS = {
	OPEN: 'open', // When iframe page is visible
	CLOSE: 'close', // when iframe page is hidden
	UPDATED: 'updated', // On iframe update
	COMPONENT_LOADED: 'component-loaded', // to hide the loader when ember component is loaded
	TOASTER_MSG: "toaster-msg", // to show toaster msg in legacy
	ENABLE_ACTIONS: 'enable-actions', // to enable the action btn
	SHOW_COMPONENT: 'show-component', // to show the ember component
	SHOW_CONFIRM_MODAL: 'show-confirm-modal', // to show the confirm modal
};

const IFRAME_CHANNEL_LIST = {
	ASSET_ASSOCIATION: 'assetAssociation',
	DEVOPS_LIST: 'devopsList',
	DEVOPS_NEW_AND_MORE:'devopsNewAndMore',
	SCHEDULE_MAINTENANCE: 'scheduleMaintenance',
	CLOUD_TAKE_ACTION: 'cloudTakeAction',
	REQUEST_TIME_OFF: 'requestTimeOff',
	USER_SKILLS_LIST: 'userSkillsList',
	USER_SKILLS_ASSOCIATE: 'userSkillsAssociate',
	TASK_GLOBAL_SEARCH_FILTER: 'taskGlobalSearchFilter',
};

export {
	IFRAME_EVENTS,
	IFRAME_CHANNEL_LIST
};

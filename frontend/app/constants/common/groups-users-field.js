const TABS = [{
	id: 'groups',
	labelKey: 'fs.common.groups'
}, {
	id: 'users',
	labelKey: 'fs.common.Users'
}];

const AGENT_SEARCH_TERMS = ['name', 'email'];
const GROUP_SEARCH_TERMS = ['name'];

const OPTION_LABEL_PATH = 'nameWithType';
const CUSTOM_EMAIL_TYPE = 'custom_email';

const SEARCH_DEBOUNCE = 300;

const getCustomEmailObj = (value) => {
	let valueObj = {
		type: CUSTOM_EMAIL_TYPE,
		address: value,
		name: value,
		displayName: value
	}
	valueObj[OPTION_LABEL_PATH] = value;
	return valueObj;
}


export {
	TABS,
  AGENT_SEARCH_TERMS,
  GROUP_SEARCH_TERMS,
  SEARCH_DEBOUNCE,
	OPTION_LABEL_PATH,
	CUSTOM_EMAIL_TYPE,
	getCustomEmailObj
}

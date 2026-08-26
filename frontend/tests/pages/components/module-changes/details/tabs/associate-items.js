import {
	create,
	clickable,
	fillable,
	value
} from 'ember-cli-page-object';

const appSelector = '[formserv-field-name="app"]';
const connectionSelector = '[formserv-field-name="connection"]';
const orgNameInput = '[formserv-field-name="orgName"] input';
const projectDropdownTrigger = '.project-dropdown-trigger.ember-basic-dropdown-trigger';
const projectInput = '.project-dropdown-trigger input.ember-power-select-search-input';
const addOptionInProjectDropdown= '.project-dropdown .ember-power-select-options li[data-option-index="0"]';
const filterBtn = '[data-test-id="filter-btn"]';
const loadMorebtn = '.load-more-btn';
const selectAllCheckBox = '#select-all-checkbox';
const AddBtn = '[data-test-id="modal-submit"]';
const filterKeyFieldInput = '.fields-container-key-dropdown input';
const selectQuerySearch = '.filter-toggle-buttons #query-filter';
const selectConditionFilter = '.filter-toggle-buttons #condition-filter';
const querySeachInput = '.query-filter-container #queryFilterInput';

export default create({
	appSelector,
	connectionSelector,
	orgName: value(orgNameInput),
	triggerProjectDropdown: clickable(projectDropdownTrigger),
	fillProject: fillable(projectInput),
	clickProjectAddOption: clickable(addOptionInProjectDropdown),
	clickFilterBtn: clickable(filterBtn),
	clickLoadMoreBtn: clickable(loadMorebtn),
	clickSelectAll: clickable(selectAllCheckBox),
	clickAddBtn: clickable(AddBtn),
	fillKeyFieldInput: fillable(filterKeyFieldInput),
	fillOrgName: fillable(orgNameInput),
	selectQuerySearch: clickable(selectQuerySearch),
	selectConditionFilter: clickable(selectConditionFilter),
	fillQueryField: fillable(querySeachInput)
})

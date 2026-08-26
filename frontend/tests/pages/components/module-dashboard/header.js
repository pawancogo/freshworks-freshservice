import { create, isVisible, clickable, collection, text, triggerable, attribute, fillable } from 'ember-cli-page-object';

export default create({
	isDashboardDropdownVisible: isVisible('[data-test-id=dashboard-dropdown-menu]'),
	openDashboardDropdown: clickable('[data-test-id=dashboard-dropdown-menu] .ember-basic-dropdown-trigger'),
	dashboardDropdownOptions: collection('[data-test-id^=dashboard-dd-item]'),
	clickDeleteDashboard: clickable('[data-test-id=dashboard-dd-item-delete]'),
	deleteDashboardModal: {
		scope: '.toggle-integration-confirmation-modal',
		title: text('#modal-title'),
		body: text('[data-test-id=ui-modal-body]'),
		confirm: clickable('[data-test-id=modal-submit]'),
	},
	isNewDashboardButtonVisible: isVisible('[data-test-id=new-dashboard-btn]'),
	clickCloneDashboard: clickable('[data-test-id=dashboard-dd-item-clone]'),
	clickEditDashboard: clickable('[data-test-id=dashboard-dd-item-edit]'),
	isMenuTriggerVisible: isVisible('[data-test-id=dashboard-burger-menu]'),
	menuTriggerText: text('[data-test-id=dashboard-burger-menu] .menu-trigger'),
	openSidebar: clickable('[data-test-id=dashboard-burger-menu] .menu-trigger'),
	closeSidebar: triggerable('keydown', '[data-test-id=dashboard-list-search]', { eventProperties: { keyCode: 27 } }),
	isNewDashboardBtnDisabled: attribute('disabled', '[data-test-id=new-dashboard-btn]'),
	dashboardLimitInfo: text('[data-test-id="dashboard-limit-info"]'),
	newDashboardLink: attribute('href', '[data-test-id=new-dashboard-btn]'),
	editDashboardLink: attribute('href', '[data-test-id=dashboard-dd-item-edit]'),
	filSearchbar: fillable('[data-test-id=dashboard-list-search]'),
	triggerSearch: triggerable('keyup', '[data-test-id=dashboard-list-search]'),
	dashboardList: collection('[data-test-id^=dashboard-item-]', {
		link: attribute('href', ''),
	}),
});

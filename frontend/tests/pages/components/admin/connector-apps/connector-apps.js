import {
	create,
	isVisible,
	count,
	clickable
} from 'ember-cli-page-object';

export default create({
	// clickables
	installAppBtn: clickable('[data-test-id="app-list-container-availableApps"] > li .mkp-app-container'),
	configureBtn: clickable('[data-test-id="app-list-container-installedApps"] > li [data-test-id="configure-app"]'),
	editSettings: clickable('[data-test-id="app-list-container-installedApps"] > li [data-test-id="edit-settings"]'),
	backToIndexPage: clickable('[data-test-id="back-to-index"]'),
	tasksInfoModalBtn: clickable('[data-test-id="task-info-trigger"] button'),
	// visibility
	isAppModalVisible: isVisible('.connector-app-modal'),
	isTasksInfoModalVisible: isVisible('.tasks-info-modal'),
	isFreeTaskVisible: isVisible('[data-test-id="free-task-container"]'),
	isPaidTaskVisible: isVisible('[data-test-id="paid-task-container"]'),
	isFullPageAppVisible: isVisible('#full-page-app-container iframe'),
	isTaskWarningVisible: isVisible('[data-test-id="paid-task-container"] .alert-warning'),
	isTaskErrorVisible: isVisible('[data-test-id="paid-task-container"] .alert-error'),
	isTaskInfoVisible: isVisible('[data-test-id="paid-task-container"] .alert-info'),
	// count
	installedAppsList: count('[data-test-id="app-list-container-installedApps"] li'),
	availableAppsList: count('[data-test-id="app-list-container-availableApps"] li')
});

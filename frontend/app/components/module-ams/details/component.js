import Component from '@glimmer/component';

import Table from 'ember-light-table';
import TimeUtil from 'freshservice/utils/time-util';
import htmlSanitize from 'freshservice/utils/html-sanitize';
import { htmlSafe } from '@ember/template';

import { A } from '@ember/array';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { isPresent } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';


import {
	LOG_TABLE_COLUMNS,
	SEVERITY_COLOR_MAP,
	LOGS_PER_PAGE,
	LOG_TABLE_COLUMNS_FOR_EMAIL
} from 'freshservice/constants/ams/details';

import { CUSTOM_SOURCE_NAMES } from 'freshservice/constants/ams/integration';
import { getAMSBadges } from 'freshservice/utils/ams-utils';

export default class Details extends Component {
	@service intl;
	@service('infinity') infiniteScroll;
	@service fetch;
	@service moment;
	@service store;
	@service modal;
	@service flashMessages;
	@service currentUser;
	@service agentsGroups;
	@service currentAccount;
	@service('module-fields') moduleFields;
	@service('alert-logs') alertLogsService;

	@tracked showSidebar = true;
	@tracked logs = A([]);
	@tracked meta = {};
	@tracked ticketStatuses = {};
	@tracked notesCount = 0;
	@tracked description = '';
	@tracked showSlider = false;
	@tracked alertFormFields = A([]);
	@tracked alertLogHeaders = A([]);

	// alert email logs
	@tracked alertLogDescription;
	@tracked alertLogDescriptionModal;
	@tracked alertLogModalTitle = this.intl.t('fs.ams.alert_logs_description');
	
	isClassicUi = window.mode === 'classic-ui';

	constructor() {
		super(...arguments);
		this.notesCount = this.args.alert.notesCount;
		this.description = htmlSanitize(this.args.alert.description, { noTags: true });
		if (this.isCustomAlertFieldsEnabled){
			this.fetchFormFields.perform();
			this.alertLogsService.fetchHeaders.perform(this.args.alert.workspaceId, this.args.alert.sourceId).then((headers) => {
				set(this, 'alertLogHeaders', headers);
			});
		}
	}

	get relativeUpdatedAt() {
		return this.args.alert
			? TimeUtil.getRelativeDateFromNow(this.args.alert.updatedAt, this.moment)
			: null;
	}

	get severity() {
		return SEVERITY_COLOR_MAP[this.args.alert.severity];
	}

	get isCustomAlertFieldsEnabled() {
		return this.currentAccount.hasTempFeature('itom_alert_custom_fields');
	}

	get columns() {
		// Get translated column header keys
		let translateColumnLabels = (column) => {
			if (!column.label && isPresent(column.labelKey)) {
				column.label = this.intl.t(column.labelKey);
			}
			return column;
		};

		if (this.args.alert.channel === CUSTOM_SOURCE_NAMES.email.toLowerCase()) {
			return LOG_TABLE_COLUMNS_FOR_EMAIL.map(translateColumnLabels)
		} else {
			return LOG_TABLE_COLUMNS.map(translateColumnLabels)
		}
	}

	get table() {
		return Table.create({
			columns: this.columns,
			rows: this.logs
		});
	}

	get isAlertArchived() {
		return this.args.alert.archived;
	}

	get badges() {
		const badgeConfig = [
			{ variant: 'archived', visibility: this.isAlertArchived },
			{ variant: 'suppressed', visibility: this.args.alert.suppressed }];
		return getAMSBadges(badgeConfig);
	}

	get breadcrumbs() {
		return [
			{
				title: this.intl.t("fs.ams.short_title"),
				testId: "go-to-alerts-list-page",
				linkToPjax: {
					transitionTo: {
						name: "alerts.index"
					}
				}
			},
			{
				title: this.args.alert.displayId,
				testId: "breadcrumb-item"
			}
		];
	}

	@(task(function* () {
		yield this.moduleFields.fetchModuleFields.perform(
			'alert',
			null,
			this.args.alert.workspaceId,
			{
				moduleFieldsUrlPrefix: 'ams',
				moduleFieldsUrlPath: 'alert-form-fields',
				moduleFieldsPayloadKey: 'alert_form_fields',
			}
		);
		this.alertFormFields = this.store.peekAll('alert-form-field');
	}).drop()) fetchFormFields;

	@(task(function* () {
		const ticketStatuses = yield this.fetch.request('ticket_statuses')
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});

		if (ticketStatuses) {
			this.ticketStatuses = ticketStatuses;
		}
	}).drop()) fetchTicketStatus;

	failureCallback() {
		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		return false;
	}

	// fetch logs EC task
	@(task(function* () {
		const params = {
			alert_id: this.args.alert.id,
			per_page: LOGS_PER_PAGE,
			page: 1
		};

		let logs = yield this.infiniteScroll.model('alert-log', params)
			.catch(this.failureCallback.bind(this));

		// update logs, meta and current page 2 after first load
		this.logs = logs;
		this.meta = { ...logs.get('meta'), page: 2 };

	}).drop().cancelOn('deactivate')) fetchLogsTask;

	@action
	async loadMore() {

		const params = {
			alert_id: this.args.alert.id,
			per_page: LOGS_PER_PAGE,
			page: this.meta.page,
			start_token: this.meta.start_token
		};

		let logs = await this.infiniteScroll.model('alert-log', params)
			.catch(this.failureCallback.bind(this));

		// update logs, meta and current page after each successfull fetch from hypertrail
		this.logs.pushObjects(logs.toArray());
		this.meta = { ...logs.get('meta'), page: +this.meta.page + 1 };
	}

	@(task(function* () {
		this.args.alert.rollbackAttributes();
		this.args.alert.acknowledgedBy = this.currentUser.userId;
		yield this.args.alert.save()
			.then(() => {
				set(this.args.alert, 'acknowledgedByName', this.agentsGroups.getAgent(this.currentUser.userId).displayName);
				this.flashMessages.clearMessages();
				this.flashMessages.success(this.intl.t('fs.ams.bulk_actions.success.acknowledge_alert'));
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.ams.bulk_actions.failure.acknowledge_alert'));
			});

	}).drop()) acknowledgeAlertTask;

	@action
	acknowledgeAlert() {
		this.acknowledgeAlertTask.perform()
	}

	@action
	didInsert() {
		this.fetchTicketStatus.perform();
		this.fetchLogsTask.perform();
	}

	@action
	onCollapse() {
		this.description = htmlSanitize(this.args.alert.description, {noTags: true});
	}

	@action
	onExpand() {
		this.description = htmlSafe(this.args.alert.description);
	}

	@action
	toggleSidebar() {
		this.showSidebar = !this.showSidebar;
	}

	@action
	updateChildren() {
		this.args.alert.reload();
	}

	@action
	toggleShowAssociationModal() {
		set(this.modal, "showAssociationModal", true);
	}

	@action
	onNotesCountUpdate(count) {
		this.notesCount = count;
	}

	@action
	onUpdateAlertLogHeaders(headers) {
		set(this, 'alertLogHeaders', headers);
	}

	@action
	cellClick(column, row) {
		this.alertLogDescription = row.get(column.valuePath);
		this.alertLogModalTitle = column.label;
		this.alertLogDescriptionModal = true;
	}
}

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task, all } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { run } from '@ember/runloop';
import { jsonStringify } from 'freshservice/utils/common';

export default class AmsServicesDetailsAssociationsChangeComponent extends Component {

	timeLimitQueryTwoMonths = { 'value': 'two_months', 'condition': 'created_at', 'operator': 'is_greater_than' };

	@service flashMessages;
	@service intl;

	@tracked associatedChangeList = [];
	@tracked changeTotalCount = 0;
	@tracked page = 1;
	@tracked priorityLabel;
	@tracked statusLabel;

	getPayload(page) {
		return {
			'query_hash': jsonStringify([this.timeLimitQueryTwoMonths]),
			'filter_name': "all",
			'order_by': "created_at",
			'order_type': "desc",
			'page': page,
			'list_headers': "true"
		};
	}

	getLabel(field, response) {
		return response.find(res => res.name === field).label;
	}

	constructor() {
		super(...arguments);
		this.fetchChangeList.perform(1);
	}

	@task(function* (page) {
		try {
			[this.associatedChangeList, this.changeTotalCount] = yield all([
				this.args.model.associatedChanges(this.getPayload(page)),
				this.args.model.associatedChanges({ ...this.getPayload(page), only: 'count' })
			])
			this.priorityLabel = this.getLabel('priority', this.associatedChangeList.headers);
			this.statusLabel = this.getLabel('status', this.associatedChangeList.headers);
		} catch(_) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop() fetchChangeList;

	@action
	setChangePageNav(page) {
		this.page = page;
		this.fetchChangeList.perform(this.page);
		run.later(() => window.scrollTo({ top: 0, behavior: 'smooth' }), 100);
	}
}

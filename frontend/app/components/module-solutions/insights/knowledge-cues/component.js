import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import Table from 'ember-light-table';
import { task } from "ember-concurrency";
import moment from 'moment';
import { SUGGESTED_CUE_TABLE_COLUMNS, ASSIGNED_CUE_TABLE_COLUMNS, CUE_TICKETS_TABLE_API } from 'freshservice/constants/solutions/knowledge-cue';

export default class ModuleSolutionsInsightsKnowledgeCuesComponent extends Component {

	@service fetch;
	@service intl;

	perPage = 10;
	
	@tracked page = 1;
	@tracked view = "suggested";
	@tracked model;
	@tracked meta = {};
	@tracked custom_headers = {};
	@tracked refreshDate;

	constructor() {
		super(...arguments);
		this.fetchModelContent.perform();
	}

	get table() {
		return Table.create({
			columns: this.columns,
			rows: this.model
		});
	}

	get checkMultiLingual() {
		return (!this.args.modelParams.language || this.args.modelParams.language == "en");
	}

	get columns(){
		let columns = this.view == "suggested" ? SUGGESTED_CUE_TABLE_COLUMNS: ASSIGNED_CUE_TABLE_COLUMNS;
		columns.forEach((column) => {
			if(!column.original_label){
				column.original_label = column.label;

			}
			if(this.custom_headers[column.valuePath]){
				column.label = this.custom_headers[column.valuePath];
			}else if (column.label) {
				column.label = this.intl.t(column.original_label);
			}
		});
		return columns;
	}

	@(task(function* () {
		let fetch_cues_url = `${CUE_TICKETS_TABLE_API}/${this.view}?page=${this.page}`;
		yield this.fetch.request(fetch_cues_url, {
			method: 'GET'
		}).then((response)=> {
			this.model = this.view == "suggested" ? response.suggested_cues : response.assigned_cues;
			this.meta = Object.assign({}, this.meta, response.meta_information);
			this.custom_headers = response.custom_headers || {};
			if(this.view === "suggested") {
				this.refreshDate = moment(response.refresh_date).format("ddd, DD MMM");
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).restartable()) fetchModelContent;

	@action
	setPageNav(page) {
		this.page = page;
		this.fetchModelContent.perform();
	}

	@action
	toggleView(view, dropdown){
		this.view = view;
		this.page = 1;
		dropdown.actions.close();
		this.fetchModelContent.perform();
	}

}

import Component from '@glimmer/component';

import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { pluralize } from 'ember-inflector';
import { inject as service } from '@ember/service';

import FieldState from 'freshservice/Class/field-state';
import { EMBER_MODULE_URLS } from "freshservice/utils/common";

export default class ModuleChangesDetailsReleaseInfoComponent extends Component {
	@tracked fields = this.store.peekAll(`${this.args.parentModule}-review`);

	@service intl;
	@service store;
	@service currentUser;
	@service flashMessages;

	targetUrl = `/${EMBER_MODULE_URLS.releases}/${this.releaseModel.id}`;

	constructor() {
		super(...arguments);
		this.fetchReviewNotes.perform();
	}

	get releaseInfoDetails() {
		return {
			addText: 'fs.changes.review.add_text',
			editText: 'fs.changes.review.edit_text',
			emptyText: 'fs.changes.review.empty_text',
			title: 'fs.changes.review.title',
			helptext: this.getModel() ? 'fs.changes.review.edit_text' : 'fs.changes.review.add_text',
			fieldName: 'change_review',
			id: 'change_review',
			successMsg: 'fs.changes.review.success_msg',
			deleteSuccessMsg: 'fs.changes.review.delete_success_msg',
			fieldState: new FieldState() // default state (editable=true,hidden=false,required=false)
		}
	}

	get parentModel() {
		return this.args.parentModel
	}

	get releaseModel() {
		return this.args.parentModel.release;
	}

	get statusName() {
		return this.releaseModel.statusNameText || this.releaseModel.statusName;
	}

	@(task(function* () {
		yield this.store.queryRecord(`${this.args.parentModule}-review`, {
			entityId: this.parentModel.id,
			entity: pluralize(this.args.parentModule)
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

	}).drop()) fetchReviewNotes;

	@action
	getCustomModel() {
		return this.store.createRecord(`${this.args.parentModule}-review`);
	}

	@action
	getModel() {
		let moduleId = `${this.args.parentModule}Id`;
		return this.fields.find(field =>  field[moduleId] === +this.parentModel.id);
	}
}

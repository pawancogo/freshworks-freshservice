import Component from '@glimmer/component';

import { run } from '@ember/runloop';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class AppComponentsTcprCommonPlanningFieldsListPlanningFieldComponent extends Component {
	@service intl;
	@service flashMessages;
	@service marketplaceAdapter;

	@tracked showFieldEditor = false;

	get model() {
		return this.args.model;
	}

	get field() {
		return this.args.field;
	}

	get moduleName() {
		return this.args.parentModule;
	}

	get attachments() {
		return this.model?.attachments;
	}

	get isLockedByCLC() {
		let fieldName = this.field.defaultField ? this.field.fieldName : `customFields.${this.field.fieldName}`;

		if(this.moduleName === 'change' && this.args.lockedPlanningFields?.includes(fieldName)) {
			return this.intl.t('fs.changes.details.planning.locked', { field: this.field.title });
		}

		return false;
	}

	@(task(function* deletePlanningFieldTask(field) {
		yield this.model.destroyRecord({
			adapterOptions: {
				moduleId: this.args.parentModel.id,
				name: field.fieldName,
				moduleName: this.moduleName
			}
		}).then(() => {
			this.flashMessages.success(field.custom ? field.deleteSuccessMsg : this.intl.t(this.field.deleteSuccessMsg));
			this.args?.onSave?.(this.field);
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'))
		});
	}).drop()) deletePlanningFieldTask;

	@action
	deleteAttachment(targetFile) {
		this.attachments.removeObject(targetFile);
	}

	@action
	openFieldEditor(isEditable) {
		if(isEditable) {
			this.showFieldEditor = true;
		}
	}

	@action
	closeCb({ didSave }) {
		this.showFieldEditor = false;
		didSave && this.args?.onSave?.(this.field);

		// ally focus handling
		run.next(() => {
			let el = document.querySelector(`.planning-field[data-id="planning-field-${this.field.id}"]`);
			if(didSave) {
				el?.focus();
			} else if(!this.model) {
				el?.querySelector('.btn.planning-field-empty')?.focus();
			}
		});
	}
}

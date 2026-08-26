import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { schedule } from '@ember/runloop';

import { DEFAULT_PLANNING_FIELDS } from 'freshservice/constants/changes/common';

export default class TcprCommonPlanningFieldsListComponent extends Component {
	@service intl;
	@service store;
	@service moduleFields;
	@service flashMessages;

	@tracked planningFields = [];

	get model() {
		return this.args.model;
	}

	get moduleName() {
		return this.args.config.module;
	}

	constructor() {
		super(...arguments);
		this.fetchPlanningFields.perform().then(() => {
			schedule('afterRender', () => { this.args.setDependencyAsLoaded('planning'); });
		});
		
	}

	@(task(function * () {
		try {
			this.planningFields = yield this.store.findAll(`${this.moduleName}-planning-field`, {
				adapterOptions: {
					moduleId: this.args.model.id
				}
			});
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchPlanningFields;


	get planningFieldsData() {
		let fields = [];
		const mappedFields = [];
		const formFields = this.moduleFields[`${this.moduleName}FormFields`];
		if(formFields) {
			fields = formFields.filter(({ fieldType }) => {
				return DEFAULT_PLANNING_FIELDS.includes(fieldType.replace('default_', '')) || fieldType === 'planning_field';
			});
		}
		fields.forEach((field) => {
			let fieldDesc = this.getPlanningField(field)?.description;
			if(fieldDesc) {
				mappedFields.push({
					label: field.label,
					description: fieldDesc
				});
			}
		});
		return mappedFields;
	}

	getPlanningField(config) {
		let moduleId = `${this.moduleName}Id`;
		return this.planningFields.find(field => {
			let fieldName = config.defaultField ? field.name : `cf_${field.name}`; 
			return (fieldName === config.name) && (field[moduleId] === +this.model.id);
		});
	}
}

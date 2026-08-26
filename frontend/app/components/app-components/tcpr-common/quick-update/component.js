import Component from '@glimmer/component';
import { run } from '@ember/runloop';
import { action } from '@ember/object';
import { alias, equal } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { MODULE_PLANNING_FIELDS } from 'freshservice/constants/common/planning-fields';
import { CUSTOM_PLANNING_FIELD, DEFAULT_PLANNING_FIELDS } from 'freshservice/constants/changes/common';

import { triggerOpenPlanningFieldEditor } from 'freshservice/utils/tcpr/common';

export default class AppComponentsTcprCommonQuickUpdateComponent extends Component {
	@service intl;
	@service store;
	@service moduleFields;
	@service('changes') changesService;

	@alias('args.module') moduleName;
	@equal('moduleName', 'change') isChangeModule;

	fields = this.store.peekAll(`${this.moduleName}-planning-field`);

	get _planningFieldsRef() {
		return this.changesService.dynamicNFSFields.fields;
	}

	get isAnyFieldVisible() {
		if (!this.isChangeModule) return true;
		if (this.isLoading) return true;
		if (!Object.keys(this._planningFieldsRef).length) return true;
		
		const isAllHidden = this.changesService?.dynamicNFSFields
			?.getDynamicNFSFieldByStateType('change-planning-field') // Update btn is for planning fields only
			?.every(({ fieldState }) => fieldState.hidden);

		return !isAllHidden;
	}

	get planningFields() {

		if(this.moduleName !== 'change'){
			return MODULE_PLANNING_FIELDS[this.moduleName];
		}

		let formFields = this.moduleFields[`${this.moduleName}FormFields`];

		let planningFields = formFields.filter(({ fieldType }) => {
			return DEFAULT_PLANNING_FIELDS.includes(fieldType.replace('default_', '')) || fieldType === 'planning_field';
		});

		let res = planningFields.map((field) => {
			let fieldObj = CUSTOM_PLANNING_FIELD(field, this.intl);
			return fieldObj;
		})

		return res;
	}

	get isLoading() {
		return this.args.isPlanningFieldsLoading || this.args.isSolutionLoading;
	}

	@action
	getFieldState({ name }, attr) {
		if (this.isChangeModule) {
			// Gets the updates aggregate field state from the changes service from Mkp & BR actions
			return this._planningFieldsRef?.[name]?.fieldState?.[attr];
		}

		let defaultState = { editable: true, hidden: false };
		return defaultState[attr];
	}

	@action
	getDropdownTextByState({ fieldName, addText, editText, custom }) {
		let moduleId = `${this.moduleName}Id`;
		let field = this.fields.filter((field) =>
			(field.name === fieldName) && (field[moduleId] === +this.args.model.id)
		);

		return field.length
			? (custom ? editText : this.intl.t(editText))
			: (custom ? addText : this.intl.t(addText));
	}

	@action
	redirectAndFocusEditor(planningField, dd) {
		dd?.actions?.close();

		this.args.switchTab('details');
		run.next(() => triggerOpenPlanningFieldEditor(planningField));
	}
}

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { action, set } from '@ember/object';
import { reads } from 'macro-decorators';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';

import { task } from 'ember-concurrency';
import { isPresent } from '@ember/utils';

import ENV from 'freshservice/config/environment';

import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';
import { PER_PAGE } from 'freshservice/constants/solutions/article';

import fieldsBuilder from 'freshservice/utils/fields-builder';
import { groupOptionsByWorkspace } from 'freshservice/utils/workspace';
import { handleFormSubmitFailure } from 'freshservice/utils/form-field-utils/common';
import { CATEGORY_LIST_URL } from 'freshservice/constants/solutions/folder';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class AppComponentsTcprCommonSolutionsModalNewComponent extends Component {

	@service store;
	@service fetch;
	@service flashMessages;
	@service currentAccount;
	@service intl;
	@service('keyboard-shortcuts.ctrl-enter') ctrlEnterService;

	@tracked model;
	@tracked schema;
	@tracked categories;
	@tracked isDefaultFolderSet = false;

	@reads('currentAccount.isMultiWorkspaceMode') isMultiWorkspaceMode;

	CATEGORY_FIELD_NAME = 'categoryId';
	FOLDER_FIELD_NAME = 'folderId';

	constructor() {
		super(...arguments);

		this.model = this.store.createRecord('article', { status: 1 });

		if (isPresent(this.args.type)) this.model.set('articleType', this.args.type);
		if (isPresent(this.args.source)) this.model.set('source', this.args.source);

		this.schema = this.prepareFormSchema();

		this.loadCategories.perform();
	}

	get disableUpdate() {
		return this.saveSolution.isRunning;
	}

	get formFieldsHash() {
		return this.schema.fields.reduce((result, field) => {
				result[field.name] = field;
				return result
		}, {});
	}

	prepareFormSchema() {
		const FORM_SCHEMA = [
			{
				name: 'title',
				label: this.intl.t('fs.common.title'),
				fieldType: 'text-field',
				required: true
			},
			{
				name: 'description',
				label: this.intl.t('fs.common.description'),
				fieldType: 'textarea-field',
				required: true,
				fieldOptions: {
					richText: true,
					useDivOnEnter: true,
					...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions,
					placeholderText: this.intl.t('fs.form.froala.description_textarea_placeholder'),
					imageUploadURL: (ENV.environment === 'development') ? `${ENV.APP.hostURL}/api/_/inline_images` : '/api/_/inline_images',
				}
			},
			{
				name: this.CATEGORY_FIELD_NAME,
				label: this.intl.t('fs.common.category'),
				fieldType: 'power-select-field',
				optionValuePath: 'id',
				optionLabelPath: 'name',
				placeholder: this.intl.t('fs.form.dropdown.select'),
				required: true,
				fieldOptions: {
					allowClear: false
				},
				choices: []
			},
			{
				name: this.FOLDER_FIELD_NAME,
				label: this.intl.t('fs.common.folder'),
				fieldType: 'power-select-field',
				optionValuePath: 'id',
				optionLabelPath: 'name',
				placeholder: this.intl.t('fs.form.dropdown.select'),
				required: true,
				fieldOptions: {
					allowClear: false
				},
				choices: []
			}
		];

		return fieldsBuilder(FORM_SCHEMA, this.intl, null, null, null, null,
			(fields, intl, fieldMap) => {
				let formSchema = [];
				fields.forEach(field => {
					let fieldConfig = fieldMap[field.fieldType](field, intl, field);
					formSchema.push(fieldConfig);

					if (field.name === this.CATEGORY_FIELD_NAME) {
						this.setESMConfigForCategoryFC(fieldConfig);
					} else if (field.name === 'title') {
						// Place status field after title field
						formSchema.push({
							name: 'status_label',
							position: null,
							inputType: 'render-component',
							fieldOptions: {
								componentPath: 'app-components/tcpr-common/solutions-modal/new/status-label'
							}
						});
					}
				});
				return formSchema;
			}
		);
	}

	setESMConfigForCategoryFC(fieldConfig) {
		if (this.isMultiWorkspaceMode) {
			fieldConfig.fieldOptions = {
				...fieldConfig.fieldOptions,
				hasGroupOptions: true,
				optionsComponent: 'ui-components/dropdown/workspace/group-option',
				selectedItemComponent: 'ui-components/dropdown/with-workspace/selected-option'
			}
		}
	}

	setChoicesForFolderField(choices) {
		let field = A(this.schema.fields).findBy('name', this.FOLDER_FIELD_NAME);

		if (!this.isDefaultFolderSet) {
			this.isDefaultFolderSet = true;

			let defaultFolder = choices.findBy('defaultFolder', true);
			defaultFolder && this.model.set(this.FOLDER_FIELD_NAME, defaultFolder[field.optionValuePath]);
		}

		set(field, 'getChoices', choices.map(choice => ({ id: choice.id, name: choice.name })));

		let selectedFolderId = this.model.folderId;

		if (selectedFolderId) {
			let _finderFn = (attr) => field.getChoices?.findIndex((choice) => selectedFolderId === choice[attr]);
			let isSelectedFolderPresentInChoices = _finderFn(field.optionValuePath);

			if (isSelectedFolderPresentInChoices === -1) this.model.set(field.name, null);
		}
	}

	// Filter categories with workspaces that entity belongs to and global workspace
	filterCategories(categories) {
		let entityWorkspaceId = parseInt(this.args.workspaceId);
		if (categories && entityWorkspaceId) {
			return categories.filter(category => [GLOBAL_WORKSPACE_DISPLAY_ID, entityWorkspaceId].includes(parseInt(category.workspace_id)));
		}
		return categories;
	}

	@task(function* () {
		yield this.fetch.request(CATEGORY_LIST_URL(this.isMultiWorkspaceMode).replace('/api/_/', ''), {
			method: 'GET'
		}).then((resp) => {
			let categories = resp.categories;
			let field = A(this.schema.fields).findBy('name', this.CATEGORY_FIELD_NAME);

			if (field) {
				if (this.isMultiWorkspaceMode) categories = this.filterCategories(categories);

				let defaultCategory = A(categories).findBy('default_category', true);
				defaultCategory && this.model.set(this.CATEGORY_FIELD_NAME, defaultCategory[field.optionValuePath]);

				categories = this.isMultiWorkspaceMode ? groupOptionsByWorkspace(categories) : categories;
				set(field, 'getChoices', categories);
			}
		});
	}).restartable() loadCategories;

	@task(function* (categoryId) {
		if (categoryId) {
			yield this.store.query('folder', {
				category_id: categoryId,
				per_page: PER_PAGE
			}).then(this.setChoicesForFolderField.bind(this));
		} else {
			this.model.set(this.FOLDER_FIELD_NAME, null);
		}
	}).restartable() loadFoldersForCategory;

	@task(function* () {
		try {
			let { validations } = yield this.model.validate();

			if (validations.isValid) {
				let res = yield this.model.save({ adapterOptions: this.parentModelConfig });

				if(res) this.args.insertSolution(this.model);
			}
		} catch(err) {
			handleFormSubmitFailure(this.flashMessages, this.intl, err, this.formFieldsHash);
		}
	}).drop() saveSolution;

	@action
	onFocusIn() {
		this.ctrlEnterService.initialize({
			container: '.solution-new-form',
			submitBtnSelector: '.solution-new-form button[type="submit"]'
		});
	}

	@action
	update(model, property, value) {
		model.set(property, value);

		if (property === this.CATEGORY_FIELD_NAME) this.loadFoldersForCategory.perform(value);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		if(this.model?.isNew) this.model.rollbackAttributes();
	}
}

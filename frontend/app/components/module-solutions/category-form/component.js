import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { isArray } from '@ember/array';
import { set, action, setProperties } from '@ember/object';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';

// utils
import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObject } from 'freshservice/utils/common';

// constants
import { NEW_CATEGORY_FORM_SCHEMA } from 'freshservice/constants/solutions/category';
import { WORKSPACE_FIELD } from 'freshservice/constants/common/form-field-configs/default';

export default class CategoryForm extends Component {
  @service store;
  @service flashMessages;
  @service intl;
  @service solutions;
  @service currentAccount;
  @service currentUser;

  modelSchema = null;
	canShowWorkspaceField = true;
  @tracked formSchema = deepCloneNestedObject(NEW_CATEGORY_FORM_SCHEMA);

  get modalTitle() {
		const defaultTitle = this.intl.t(this.args.editAction ? "fs.solutions.actions.update.category" : "fs.solutions.actions.create.category");
		if(this.args.editAction && this.solutions.hasMultiLingual && !this.solutions.isDefaultLanguage)
			return defaultTitle.concat(` (${this.solutions.get('currentLanguage.name')})`);
		return defaultTitle;
	}

  constructor() {
		super(...arguments);

		translatePaths(NEW_CATEGORY_FORM_SCHEMA, this.intl);

		let categoryModel = this.args.editAction ? this.args.editCategory : this.store.createRecord('category', {});

		this.modelSchema = categoryModel;

		if(this.solutions.hasMultiLingual && !this.solutions.isDefaultLanguage) {
			if(this.translation === undefined || this.translation === null) {
				this.translationUnavailable = true;
				this.modelSchema.set('translations', Object.assign({[this.solutions.currentLang]: {name: this.modelSchema.name, description: this.modelSchema.description}}, this.modelSchema.translations));
			}
			else if(this.translation.description === undefined || this.translation.description === null || this.translation.description === "") {
				set(this.modelSchema, `translations.${this.solutions.currentLang}.description`, this.modelSchema.description)
			}
			if(!this.solutions.isDefaultLanguage && !this.translationUnavailable) {
				setProperties(this, {
					translatedName: this.modelSchema.get(`translations.${this.solutions.currentLang}.name`),
					translatedDescription: this.modelSchema.get(`translations.${this.solutions.currentLang}.description`)
				});
			}
		}
	}

	get translation() {
		return this.modelSchema.get(`translations.${this.solutions.currentLang}`);
	}

	get isWorkspaceHidden() {
		return this.canShowWorkspaceField && this.currentAccount.isSingleWsMode;
	}

  willDestroy() {
		super.willDestroy(...arguments);

		if(this.solutions.hasMultiLingual && !this.solutions.isDefaultLanguage) {
			if(!this.solutions.isDefaultLanguage && !this.successfulSave)
				this.handleTranslationRollback();
		}

		this.modelSchema.rollbackAttributes();
	}

  handleTranslationRollback() {
	if(this.translationUnavailable) {
		this.modelSchema.set(`translations.${this.solutions.currentLang}`, null);
	}
	else {
		this.modelSchema.setProperties({
			[`translations.${this.solutions.currentLang}.name`]: this.translatedName,
			[`translations.${this.solutions.currentLang}.description`]: this.translatedDescription
		  });
	}
  }

    @(task(function* (category) {
		let {
			validations
		} = yield category.validate();

		// in case of non primary language, we do not check for dirty attributes as save will always be enabled
		if (validations.isValid && (category.hasDirtyAttributes || this.solutions.isNotDefaultLanguage)) {

			set(category, 'translations', Object.assign({}, category.get('translations')));
			yield category.save().then(() => {

				this.flashMessages.success(this.intl.t(`fs.solutions.actions.${this.args.editAction ? 'updated' : 'created'}.category`));
				set(this, 'successfulSave', true);
				// close modal after update/create

				this.args.editAction ? this.args.updateModal("editCategoryModal", false) : this.args.updateModal("newCategoryModal", false);

			}).catch((e) => {

				if(isArray(e.errors) && e.errors[0].code === 'duplicate_value') {
					this.flashMessages.danger(this.intl.t('fs.solutions.category.errors.name'));
				}else {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				}

			});
		}
	}).drop()) dispatchAction;

	@action
	update(model, property, value) {
		set(model, property, value);
	}

	@action
	closeAction() {
		// this action is passed to modal because it cannot directly mutate the passed arg toggleModal
		this.args.editAction ? this.args.updateModal("editCategoryModal", false) : this.args.updateModal("newCategoryModal", false);
	}

	@action
	addWorkspaceField() {
		if(!this.canShowWorkspaceField) {
			return
		}

		const workspaceField = { ...WORKSPACE_FIELD };
		translatePaths(WORKSPACE_FIELD, this.intl);
		set(workspaceField, 'getChoices', this.workspaces);
		set(workspaceField, 'editable', this.workspaces.length > 1);
		set(workspaceField, 'hidden', this.currentAccount.isSingleWsMode);
		const fields = [...this.formSchema.fields, workspaceField];
		set(this.formSchema, 'fields', fields);
	}

	get workspaces() {
		const _workspaces = this.currentUser.getPrivilegedWorkspaces('publish_solution');
		// set workspace if only one option present
		if (_workspaces.length === 1) {
			set(this.modelSchema, 'workspaceId', (_workspaces[0] || _workspaces.firstObject).id);
		}
		return _workspaces;
	}

}

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { set, action, setProperties } from '@ember/object';
import { task } from 'ember-concurrency';
export default class FolderForm extends Component{
	@service intl;
	@service store;
	@service solutions;

	@tracked toggleFolderLocation = false;
	@tracked folderValue = null;

	constructor() {
		super(...arguments);
		this.loadFolder.perform();
	}

	willDestroy() {
		super.willDestroy(...arguments);

		// for approvals to hide errors on cancel
		set(this, 'model.hasErrors', false);

		if(this.solutions.hasMultiLingual && !this.solutions.isDefaultLanguage && this.model.hasDirtyAttributes) {
			this.handleTranslationRollback();
		}

		this.model.rollbackAttributes();
	}

	handleTranslationRollback() {
		if(this.translationUnavailable) {
			this.model.set(`translations.${this.solutions.currentLang}`, null);
		}
		else {
			this.model.setProperties({
				[`translations.${this.solutions.currentLang}.name`]: this.translatedName,
				[`translations.${this.solutions.currentLang}.description`]: this.translatedDescription
			});
		}
	}

	@(task(function* () {
		let folderSchema;

		if(this.args.editAction) {
			folderSchema = yield this.store.findRecord('folder', this.args.editFolder.id);

		} else {
			let category;
			if(this.solutions.selectedCategoryId) {
				category = this.store.peekRecord('category', this.solutions.selectedCategoryId);
			}
			folderSchema = this.store.createRecord('folder', {
				categoryId: (category && !category.defaultCategory) ? category.id : undefined,
				visibility: '1'
			});

		}

		set(this, 'model', folderSchema);

		if(this.solutions.hasMultiLingual && !this.solutions.isDefaultLanguage) {
			if(this.translation === undefined || this.translation === null) {
				this.translationUnavailable = true;
				this.model.set('translations', Object.assign({[this.solutions.currentLang]: {name: this.model.name, description: this.model.description}}, this.model.translations));
			}
			else if(this.translation.description === undefined || this.translation.description === null || this.translation.description === '') {
				this.model.set('translations', Object.assign({}, this.model.translations, {[this.solutions.currentLang]: {name: this.translation.name, description: this.model.description}}));
			}
			if(!this.solutions.isDefaultLanguage && !this.translationUnavailable) {
				setProperties(this, {
					translatedName: this.model.get(`translations.${this.solutions.currentLang}.name`),
					translatedDescription: this.model.get(`translations.${this.solutions.currentLang}.description`)
				});
			}
		}
	}).drop()) loadFolder;

	get translation() {
		return this.model.get(`translations.${this.solutions.currentLang}`);
	}

	get modalTitle() {
		let defaultTitle = this.intl.t(this.args.editAction ? 'fs.solutions.actions.update.folder' : 'fs.solutions.actions.create.folder');
		if(this.args.editAction && this.solutions.hasMultiLingual && !this.solutions.isDefaultLanguage)
			return defaultTitle.concat(` (${this.solutions.get('currentLanguage.name')})`);
		return defaultTitle;
	}

	get categoryList() {
		return this.store.peekAll('category').filter(category => !category.defaultCategory);
	}

	@action
	cancelFolder() {
		this.args.editAction ? this.args.updateModal('editFolderModal', false) : this.args.updateModal('newFolderModal', false);
	}

	@action
	showHideHierarchyForm(option, folderValue) {
		set(this, 'toggleFolderLocation', option);
		this.folderValue = folderValue?.map(val => val.title) || this.folderValue;
	}

}

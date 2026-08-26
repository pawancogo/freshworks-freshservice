import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action, set } from '@ember/object';
import ENV from 'freshservice/config/environment';
import { getOwner } from '@ember/application';
// import { run } from '@ember/runloop';
//constants
import { PER_PAGE, PUBLISHED_STATE } from 'freshservice/constants/solutions/article';
import { getAutocompleteSearchUrl, groupOptionsByWorkspace } from 'freshservice/utils/workspace';

export default class Form extends Component {
	@service store;
	@service flashMessages;
	@service solutions;
	@service intl;
	@service fetch;
	@service router;
	@service currentUser;
	@service currentAccount;
	@tracked model;
	@tracked tagsUrl;

	agentUrl = ENV.environment === 'development' ? `${ENV.APP.hostURL}/search/autocomplete/agents` : '/search/autocomplete/agents';

	get folderSchema() {
		if (this.model.categoryId !== undefined) {
			return {
				link: `${this.fetch.host}solutions/folders?category_id=${this.model.categoryId}&per_page=${PER_PAGE}`
			};
		}
		return { link: "" };
	}

	constructor() {
		super(...arguments);
		this.loadComponentDependecies.perform();
	}

	get formFields() {
		return {
			category: {
				schema: {
					link: `${this.fetch.host}solutions/categories?per_page=${PER_PAGE}${this.currentAccount.isMultiWorkspaceMode ? '&associate_workspace=true' : ''}`
				},
				// used only for multiworkspace mode
				fieldOptions: {
					hasGroupOptions: this.currentAccount.isMultiWorkspaceMode,
					overrideChoices:  (categories) => {
						categories = categories.filter(category => !category.default_category);
						return this.currentAccount.isMultiWorkspaceMode ? groupOptionsByWorkspace(categories) : categories;
					}
				}
			},
			keywords: {
				fieldOptions: {
					multiple: true,
					creatable: true,
					searchMessage: this.intl.t('fs.common.type_to_add')
				}
			}
		};
	}

	@(task(function*() {
		if (this.args.newArticle) {
			let articleSchema = yield this.store.createRecord('article', {
				status: PUBLISHED_STATE
			});
			let setCategory = true;
			this.model = articleSchema;
			// for new aritcle
			if (this.solutions.selectedCategoryId) {
				const category = yield this.store.peekRecord('category', this.solutions.selectedCategoryId);
				// to not allow defaultCategory in ESM mode
				setCategory = !category.defaultCategory;
			}
			if (setCategory) {
				if (this.solutions.selectedFolderId) {
					// preset category and folder names
					this.model.categoryId = this.solutions.selectedCategoryId;
					this.model.folderId = this.solutions.selectedFolderId;
				} else if (this.solutions.selectedCategoryId) {
					// preset category names
					this.model.categoryId = this.solutions.selectedCategoryId;
				}
			}
			this.model.author = {
				user_id: this.currentUser.userId,
				value: this.currentUser.userName
			};
			this.model.isArticleFromExternalUrl = true;
		} else {
			this.model = this.args.formModel;
			this.model.isArticleFromExternalUrl = true;
		}
		set(this, 'model.hasErrors', false);
		this.setTagsSearchAutocompleteUrl.perform(this.model.categoryId);
	}).drop()) loadComponentDependecies;

	closeModal() {
		let flashText;
		if (this.args.newArticle) {
			flashText = this.intl.t('fs.solutions.actions.created.article_external');
			this.args.updateModal("newArticleFromExternalURLModal", false);

			if(this.router.currentRouteName) {
				getOwner(this).lookup(`route:${this.router.currentRouteName}`).refresh();
			}

		} else {
			flashText = this.intl.t('fs.solutions.actions.updated.article');
			this.args.updateModal("editShowArticleModal", false);
		}
		this.flashMessages.success(flashText);
	}

	@(task(function*(model) {
		model.translatedCategoryName = "";
		model.translatedFolderName = "";
		let {
			validations
		} = yield model.validate();
		if (validations.isValid && model.hasDirtyAttributes) {
			set(model, 'hasErrors', false);
			yield model.save().then(() => {
				this.closeModal.call(this);
			}).catch((e) => {
				if (typeof e.errors !== 'undefined') {
					if (e.errors[0].status == '403') {
						this.flashMessages.danger(this.intl.t('fs.solutions.folder.no_access'));
					} else {
						const error = e.errors[0].detail || e.errors[0];
						if (error && error.code === "invalid_value") {
							this.flashMessages.danger(error.message);
						} else {
							this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
						}
					}
				} else {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				}
			});
		} else {
			set(model, 'hasErrors', true);
		}
		// else if (validations.isValid) {
		// 	this.closeModal();
		// }
	}).drop()) dispatchAction;

	@(task(function*(categoryId) {
		const options = { module: 'solutions', path: 'tags', setHost: true, currentAccount: this.currentAccount };
		if (categoryId) {
			const category = yield this.store.peekRecord('category', categoryId);
			options['workspaceId'] = category?.workspaceId;
		}
		this.tagsUrl = getAutocompleteSearchUrl(options);
	}).drop()) setTagsSearchAutocompleteUrl;

	/*
	willDestroy() {
		super.willDestroy(...arguments);
		//while closing modal, model attributes is not getting rollbacked in parent UI so added next call here
		run.next(() => {
			if (this.model) {
				this.model.rollbackAttributes();
			}
		});
	}*/

	@action
	onFieldChange(model, property) {
		if (property === 'categoryId') {
			this.model.folderId = null;
			this.setTagsSearchAutocompleteUrl.perform(model.categoryId);
		}
	}

	@action
	cancelArticle() {
		if(this.args.newArticle) {
			this.args.updateModal("newArticleFromExternalURLModal", false);
		} else {
			this.args.updateModal("showArticle", true);
			this.args.updateModal("editShowArticleModal", true);
		}
		this.model && this.model.rollbackAttributes();

		if(!this.model.isNew && !this.model.isDeleted) {
			this.model.reload();
		}
	}
}

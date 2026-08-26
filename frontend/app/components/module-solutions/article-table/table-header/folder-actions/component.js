import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import EmberObject, { action } from '@ember/object';
import { getOwner } from '@ember/application';
import { task } from 'ember-concurrency';
import { validator, buildValidations } from 'ember-cp-validations';
import { set, setProperties } from '@ember/object';
import { tracked } from '@glimmer/tracking';


const deleteFolderValidation = buildValidations({
	confirmFolderName: validator('confirmation', {
		on: 'folderName',
		messageKey: 'fs.common.no_name_match'
	})
});


export default class FolderActions extends Component {
	@service router;
	@service solutions;
	@service currentAccount;
	@service flashMessages;
	@service intl;

	@tracked moveFolderToTrashModal   = false;
	@tracked editFolderModal   = false;
	@tracked reorderModal      = false;
	@tracked reorderModelName  = null;
	@tracked isArticleModal    = true;
	// eslint-disable-next-line ember/no-classic-classes
	@tracked deleteFolderModel = EmberObject.extend({ folderName: this.model.name, confirmFolderName: ''})
																.reopen(deleteFolderValidation)
																.create(getOwner(this).ownerInjection());

	get model() {
		return this.args.model;
	}

	get isMspAccount() {
		return this.currentAccount.msp || this.currentAccount.hasFeature('msp_plugin');
	}

	get isItsmMultiplePortalsEnabled() {
		return this.currentAccount.hasTempFeature('esm_multiple_portals_itsm') && this.currentAccount.hasFeature('multiple_portals_itsm') && !this.isMspAccount;
	}

	get disablePortalLink() {
		return this.isItsmMultiplePortalsEnabled && !this.model.accessibleInPortal;
	}

	get folderLink() {
		return `/support/solutions/folders/${this.model.id}`;
	}

	get isArticleReorderVisible() {
		if(this.solutions.hasMultiLingual && !this.solutions.isDefaultLanguage)
			return false
		return this.args.articleCount > 1;
	}

	get isFolderReorderVisible() {
		if(this.solutions.hasMultiLingual && !this.solutions.isDefaultLanguage)
			return false;
		return (this.currentAccount.isSolutionFolderHierarchyAllowed && this.args.folderCount > 1);
	}

	get hasDataRecovery() {
		return this.currentAccount.hasTempFeature('er_solution_soft_delete');
	}

	@action
	afterMoveToTrash() {
		this.moveFolderToTrashModal = false;
		this.router.transitionTo('solutions.index.categories.index', this.model.categoryId);
	}

	@action
	udpateDeletFolderProperties() {
		this.deleteFolderModel.set('folderName', this.model.name);
	}

	@(task(function*(model, deleteFolderModel) {
		let { validations } = yield deleteFolderModel.validate();

		if (validations.isValid && deleteFolderModel.folderName === deleteFolderModel.confirmFolderName) {

			// hasErrors to be set explicitly, if individual fields used from ember form addon
			set(deleteFolderModel, 'hasErrors', false);

			yield model.destroyRecord().then(() => {
				this.flashMessages.success(this.intl.t('fs.solutions.actions.deleted.folder'));
				set(this, 'deleteFolderModal', false);
				this.router.transitionTo('solutions.index.categories.index', this.model.categoryId);
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});

		} else {
			set(deleteFolderModel, 'hasErrors', true);
		}
	}).drop()) deleteFolder;

	@action
	cancelAction(model, deleteModal) {
		if (deleteModal) {
			// POJO model has no rollbackAttributes
			setProperties(model, {
				confirmFolderName: '',
				hasErrors: false
			});
		}
	}

	@action
	openReorderModal(modelName) {
		this.reorderModal = true;
		this.reorderModelName = modelName;
		this.isArticleModal = modelName === 'article';
	}

	@action
	updateModal(...params) {
		//params: modal name and value
		set(this, params[0], params[1]);
	}
}

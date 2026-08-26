import classic from 'ember-classic-decorator';
import { inject as service } from '@ember/service';
import Component from '@ember/component';
import EmberObject, { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { getOwner } from '@ember/application';
import { validator, buildValidations } from 'ember-cp-validations';
import { set, setProperties } from '@ember/object';
import { tracked } from '@glimmer/tracking';

// POJO validator for delete category
@classic
class deleteCategoryModel extends EmberObject.extend(buildValidations({
		confirmCategoryName: validator('confirmation', {
			on: 'categoryName',
			messageKey: 'fs.common.no_name_match'
		})
	})) {
	//Class starts here
	categoryName = '';
	confirmCategoryName = '';
}

@classic
export default class CategoryActions extends Component {
	@service router;
	@service solutions;

	@tracked moveCategoryToTrashModal = false;

	editCategoryModal = false;
	deleteCategoryModel = deleteCategoryModel;

	get hasDataRecovery() {
		return this.currentAccount.hasTempFeature('er_solution_soft_delete');
	}

	init() {
		super.init(...arguments);

		// category destroy POJO model with validation
		this.setProperties({
			deleteCategoryModel: this.deleteCategoryModel.create(getOwner(this).ownerInjection()),
			'deleteCategoryModel.categoryName': this.model.name
		});
	}

	didRender() {
		super.didRender(...arguments);
		// update category name on POJO model, on creation of new categories
		set(this, 'deleteCategoryModel.categoryName', this.model.name);
	}

	@(task(function*(model, deleteCategoryModel) {
		let { validations } = yield deleteCategoryModel.validate();

		if (validations.isValid && deleteCategoryModel.categoryName === deleteCategoryModel.confirmCategoryName) {

			// hasErrors to be set explicitly, if individual fields used from ember form addon
			set(deleteCategoryModel, 'hasErrors', false);

			yield model.destroyRecord().then(() => {
				this.flashMessages.success(this.intl.t('fs.solutions.actions.deleted.category'));
				set(this, 'deleteCategoryModal', false);
				// redirect to all articles page if a category is deleted
				this.router.transitionTo('solutions.index.all_articles', 'all_articles');
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
		} else {
			set(deleteCategoryModel, 'hasErrors', true);
		}
	}).drop())
	deleteCategory;

	@action
	cancelAction(model, deleteModal) {
		if (deleteModal) {
			// POJO model has no rollbackAttributes
			setProperties(model, {
				confirmCategoryName: '',
				hasErrors: false
			});
		}
	}

	@action
	afterMoveToTrash() {
		this.moveCategoryToTrashModal = false;
		this.router.transitionTo('solutions.index.all_articles', 'all_articles');
	}

	@action
	openMoveToTrashModal() {
		this.moveCategoryToTrashModal = true;
	}

	@action
	updateModal(...params) {
		//params: modal name and value
		set(this, params[0], params[1]);
	}
}

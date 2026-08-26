import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { assert } from '@ember/debug';
import { isEmpty, isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';

/**
 * This component is used for showing the details page for TCPR modules with navigation.
 */
export default class AppComponentsSummaryCarouselComponent extends Component {
  @reads('args.items') items;
  @reads('args.config') config;
  @reads('args.config.detailsRoute') detailsRoute;
  @reads('args.config.summaryComponent') summaryComponent;

  @tracked options = {};
  @tracked position = this.args.currentPosition || 0;
  @tracked isLoading = false;

	@service('module-fields') moduleFieldsService;

  get currentItem() {
    return this.getItem(this.position);
  }

  get detailsLink() {
    return `#${this.currentItem.humanDisplayId}`;
  }

  get isNextEnabled() {
    return this.isLoading || isEmpty(this.getItem(this.position + 1));
  }

  get isPrevEnabled() {
    return this.isLoading || isEmpty(this.getItem(this.position - 1));
  }

  get isFormFieldsLoading() {
    return this.config.areFormFieldsRequired && this.loadFormFields.isRunning;
  }

  /**
   * This task is used to load the form fields for the required TCPR module
   */
  @task(function* () {
		yield this.moduleFieldsService.fetchModuleFields.perform(this.config.moduleName, false, this.currentItem.workspaceId);
    this.options.formFields = this.moduleFieldsService[`${this.config.moduleName}FormFields`];
	}).restartable() loadFormFields;

  constructor() {
    super(...arguments);
    // Assert mandatory params
		assert(
			'Details show route is required',
			isPresent(this.detailsRoute)
		);
    assert(
			'Summary component is required',
			isPresent(this.summaryComponent)
		);
    if(this.config.areFormFieldsRequired) {
      this.loadFormFields.perform();
    }
  }

  /**
   * @param {Number} position 
   * @returns Item with the passed position in list of items
   */
  getItem(position) {
    return this.items.objectAt?.(position) || this.items?.[position];
  }

  /**
   * Will move to the previous item in the list
   */
  @action
  moveToPrev() {
    this.position = this.position - 1;
  }

  /**
   * Will move to the next item in the list
   */
  @action
  moveToNext() {
    this.position = this.position + 1;
  }

  /**
   * 
   * @param {Boolean} value
   * Will set the loading state to the passed value. Used for child component summary loading.
   */
  @action
  setLoading(value) {
    this.isLoading = value;
  }
}

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { reads } from 'macro-decorators';

export default class RadioListField extends Component {
  @reads('args.onSearchInput') onSearchInput;
  @tracked searchTerm = '';

  @service intl;

  get searchPlaceholder() {
    return this.args.searchPlaceholder || this.intl.t('fs.common.search');
  }

  @action
  setSearchTerm(model, fieldName, value) {
    this.searchTerm = value?.trim();
    this.onSearchInput?.(this.searchTerm);
  }

  @action
  updateValue(object, property, value) {
    if(this.args.onUpdate) {
      this.args.onUpdate(object, property, value);
    }
    else {
      set(object, property, value);
    }
  }

  @action
  clearSearch() {
    this.searchTerm = '';
    this.onSearchInput?.(this.searchTerm);
  }
}

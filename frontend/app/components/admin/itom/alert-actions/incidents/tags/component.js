import Component from '@glimmer/component';
import { action } from '@ember/object';
import { URLS } from 'freshservice/constants/search';
import { reads } from 'macro-decorators';

export default class AdminItomAlertActionsIncidentsTagsComponent extends Component {

  tagsUrl = URLS.TAGS_SEARCH;

  @reads ('args.showError') showError;
  @reads ('args.model.actions') modelActions;

  @action
  onUpdateTags(object, fieldName, newValue){
    this.args.model.actions[fieldName] = newValue;
  }

}

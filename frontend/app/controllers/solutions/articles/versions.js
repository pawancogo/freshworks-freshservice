import Controller from '@ember/controller';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class ArticleVersionController extends Controller {
  queryParams = ['version_id'];

  @tracked version_id = null;

  @action
  resetQueryParams() {
    this.version_id = null;
  }
}

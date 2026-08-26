import Controller from '@ember/controller';
import { action } from '@ember/object';

export default class CatalogRequestItemPreviewController extends Controller {
  queryParams = ['preview', 'lang'];

  @action
  onCancel() {
    window.close();
  }

}

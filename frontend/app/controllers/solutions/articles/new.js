import Controller from '@ember/controller';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
export default class ArticleNewController extends Controller {
    queryParams = ['prompt', 'cloneFrom'];
    @tracked prompt = null;
    @tracked cloneFrom = null;

		@action
		resetQueryParams(){
			this.prompt=null;
			this.cloneFrom=null;
		}
}

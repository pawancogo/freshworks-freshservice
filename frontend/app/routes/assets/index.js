import Route from '@ember/routing/route';
import { openUrl} from "freshservice/utils/common";

export default class IndexRoute extends Route {
	redirect() {
		//Redirecting to 404 until we move Assets module to Ember
		openUrl('404.html');
	}
}

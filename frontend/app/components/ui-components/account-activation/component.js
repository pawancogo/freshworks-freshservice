import Component from '@glimmer/component';
import {inject as service} from '@ember/service';

export default class AccountActivation extends Component {
	@service currentUser;
}

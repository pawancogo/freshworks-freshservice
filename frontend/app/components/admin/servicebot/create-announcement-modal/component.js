import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class CreateAnnouncementModalComponent extends Component {
	@service store;
	newAnnouncement = this.store.createRecord('announcement');
}


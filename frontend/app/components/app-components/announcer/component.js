import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class AnnouncerComponent extends Component {
  @service announcer;
  
  get messages() {
    return this.announcer.get('messages');
  }
}
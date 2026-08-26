import Component from '@glimmer/component';
import { loc, underscore } from '@ember/string';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';

/*
* Component: SubjectCellWithoutPopover
* This cell component is a link to the show page of the entity.
* It is a lineclamp limited to two lines and does not have a popover.
* It has an optional text suffix - usually the human display id of the entity.
*/

const MODULES_WITH_PARENT_TICKET = ['onboarding-request', 'offboarding-request'];
export default class SubjectCellWithoutPopover extends Component {

  @service currentUser;
  @reads('args.options.config') config;
  @reads('args.options.module') module;
  @reads('args.row') row;

  get entity() {
    if(MODULES_WITH_PARENT_TICKET.includes(this.module)) {
      let entity = this.row.parentTicket || {};
      return { 
        ...entity,
        displayId: entity.display_id || '', 
        humanDisplayId: entity.human_display_id || '' 
      };
    }
    return this.row;
  }

  get toRoute() {
    if(MODULES_WITH_PARENT_TICKET.includes(this.module)) {
      return this.entity.display_id ? 'tickets.show.index' : '';
    }
    return this.config.showRoute;
  }

  get entityModelId() {
    // For parent ticket in ONB, OFB requests and Journey requests - displayId is the model id.
    return this.entity.displayId;
  }

  get unEscappedContent() {
    return unEscapeSpecialChars(this.args.value);
  }

  get textSuffix() {
    return this.entity.humanDisplayId ? `#${this.entity.humanDisplayId}` : '';
  }

  get showPageUrl() {
    return this.config.showPageUrl ? loc(this.config.showPageUrl, [this.row.id]) : this.row.supportPageLink;
  }

  get isCompactView() {
    return this.module && this.currentUser.preferences[`${underscore(this.module)}_ui_preference`] === "compact";
  }
}
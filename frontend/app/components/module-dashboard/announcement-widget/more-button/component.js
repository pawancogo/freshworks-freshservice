import Component from '@glimmer/component';
import { action } from "@ember/object";
import { inject as service } from '@ember/service';

export default class MoreButtonComponent extends Component {
    @service currentUser;

    get announcement() {
        return this.args.announcement;
    }

    get canEditHisOwn() {
        return this.currentUser.hasAbilities(['create_announcements'], this.announcement?.workspaceId) &&
                !this.currentUser.hasAbilities(['edit_announcements'], this.announcement?.workspaceId) &&
                this.currentUser.userId == this.announcement?.createdById
    }

    get canEdit() {
        return this.canEditHisOwn || this.currentUser.hasAbilities(['edit_announcements'], this.announcement?.workspaceId);
    }

    @action
    stopPropagation(ev) {
        ev.stopPropagation();
    }

    @action
    handleOnEditClick(dropdown) {
        this.args.handleOnEditClick(this.announcement);

        dropdown.actions.close();
    }

    @action
    handleOnDeleteClick(dropdown) {
        this.args.handleOnDeleteClick(this.announcement);

        dropdown.actions.close();
    }
}

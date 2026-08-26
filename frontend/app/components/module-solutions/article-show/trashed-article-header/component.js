import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

/**
 * Header and actions for viewing a trashed article (restore, permanent delete).
 * Owns restore and permanent-delete modal state; invokes callbacks after success.
 */
export default class ArticleShowTrashedArticleHeaderComponent extends Component {
  @tracked showRestoreModal = false;
  @tracked showPermanentDeleteModal = false;

  get canPermanentDelete() {
    return this.args.canPermanentDelete ?? false;
  }

  @action
  closeDropdown(dropdown) {
    dropdown.actions.close();
  }

  @action
  handlePermanentDeleteClick(dropdown, event) {
    event.preventDefault();
    this.closeDropdown(dropdown);
    this.showPermanentDeleteModal = true;
  }
}

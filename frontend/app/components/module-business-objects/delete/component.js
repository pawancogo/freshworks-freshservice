import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

export default class DeleteComponent extends Component {
  @service intl;
  @service flashMessages;

  constructor() {
    super(...arguments);
  }

  @action
  deleteEntity() {
    if (this.args.deleteEntity) {
      return this.args.deleteEntity();
    }
    this.args.entity.destroyRecord().then(() => {
      this.args.closeDeleteModal();
    }).catch(() => {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    });
  }
}

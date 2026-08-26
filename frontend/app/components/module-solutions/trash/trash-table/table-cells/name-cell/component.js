import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class NameCell extends Component {
    @service solutions;

    @tracked itemDetailsModal = false;

    get type() {
        return this.args.options?.config?.type;
    }

    get isActionsDisabled() {
        return this.args.options?.config?.isActionsDisabled === true;
    }

    get name() {
        return this.args.row?.translations?.[this.solutions.currentLang]?.name || this.args.row?.name;
    }

    @action
    closeModal() {
        this.itemDetailsModal = false;
    }

    @action
    onRestore() {
        this.closeModal();
        // Restore from folder preview: use row Restore button; single-item restore is in RestoreConfirmModal.
        this.args.options?.config?.refreshTrashView();
    }

    @action
    openModal(event) {
        event.preventDefault();
        this.itemDetailsModal = true;
    }
}

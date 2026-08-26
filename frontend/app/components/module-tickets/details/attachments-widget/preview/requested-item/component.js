import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class ModuleTicketsAttachmentsWidgetPreviewRequestedItemComponent extends Component {
    @service store;

    get requestedItem() {
        return this.store.peekRecord('requested-item', this.args.requestedItemId);
    }
}

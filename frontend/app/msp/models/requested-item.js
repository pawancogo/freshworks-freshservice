import RequestedItem from 'freshservice/models/requested-item';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed } from '@ember/object';

export default class MSPRequestedItem extends RequestedItem {
    // eslint-disable-next-line ember/require-computed-property-dependencies
    @computed('ticket.workspaceId')
    get workspaceId() {
        // Return the ticket's workspaceId if available and no explicit workspaceId is set
        if (!this._workspaceId && this.ticket?.workspaceId) {
            return this.ticket.workspaceId;
        }
        return this._workspaceId;
    }

    set workspaceId(value) {
        this._workspaceId = value;
    }

    // Initialize the internal workspaceId property
    _workspaceId = null;
}
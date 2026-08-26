import Component from '@glimmer/component';

import { action } from '@ember/object';
import { inject as service } from '@ember/service';

const ENTITY_DETAIL_PATH = {
    ticket: '/a/tickets'
}
export default class AdminAssignmentPoliciesPreviewEntityCardComponent extends Component {
    @service intl;
    @service store;
    @service agentsGroups;

    none = null;
    detailsLink = `${ENTITY_DETAIL_PATH[this.args.moduleType]}/${this.args.entity.displayId}`;
    summaryElementId = `entity-summary-${this.args.entity.id}`;

    get entitySummaryContainer() {
        return document.getElementById(this.summaryElementId);
    }

    get entity() {
        return this.args.entity;
    }

    get group() {
        return this.entity.groupId ? this.store.peekRecord('group', this.entity.groupId) : this.none;
    }

    get agent() {
        return this.entity.responderId ? this.store.peekRecord('agent', this.entity.responderId) : this.none;
    }

    constructor() {
        super(...arguments);
        this.none = { name: this.intl.t('fs.common.none') };
    }

    @action
    onCardClick() {
        this.args.onSelect?.();
    }
}

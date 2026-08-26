import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';

export default class AdminAssignmentPoliciesReorderItemsComponent extends Component {
    @tracked policiesList = A([]);
    draggedItems = new Set();

    @service intl;
    @service flashMessages;
    @service fetch;

    wsPrefix = workspaceUrlPrefix();
    initialItemsPos = [];

    constructor() {
        super(...arguments);
        this.fetchPolicies.perform();
    }

    get indexOptions() {
        return [...this.policiesList.keys()].map(i => i + 1);
    }

    @action
    onStackValueChange(policy, prevIndex, currentIndex ) {
        this.policiesList.removeAt(prevIndex);
        this.policiesList.insertAt(currentIndex - 1, policy);
    }

    handleError(err) {
        const errorMsg = err.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
        this.flashMessages.danger(errorMsg);
    }

    preparePayload() {
        const initialPos = this.initialItemsPos.reduce((obj, item, index) => {
            obj[item.id] = index + 1;
            return obj;
        }, {})
        const reorderedPos = this.policiesList.reduce((obj, item, index) => {
            obj[item.id] = index + 1;
            return obj;
        }, {})
        return {
            initial_items_position: initialPos,
            reorderlist: reorderedPos,
            reordered_items: [...this.draggedItems]
        }
    }

    @(task(function* () {
        yield this.fetch.request(`${this.wsPrefix}assignment-policies?page=1&per_page=100&active=true`)
        .then(res => {
            this.policiesList = A(res.policies);
            this.initialItemsPos = [...res.policies];
        })
        .catch(err => {
            this.handleError(err);
        })
    }).drop())
    fetchPolicies;

    @(task(function* () {
        yield this.fetch.request(`${this.wsPrefix}assignment-policies/reorder_policies`, {
            method: 'PUT',
            body: this.preparePayload()
        })
        .then(() => {
            this.flashMessages.success(this.intl.t('fs.assignment_policies.reorder_success_msg'));
            this.args.toggleReorder();
        })
        .catch(err => {
            this.handleError(err);
        })
    }).drop())
    saveReorder;

    @action
    onDragEnd(event) {
        let { sourceIndex, targetIndex, draggedItem } = event;
        this.policiesList.removeAt(sourceIndex);
        this.policiesList.insertAt(targetIndex, draggedItem);
        this.draggedItems.add(draggedItem.id);
    }
}

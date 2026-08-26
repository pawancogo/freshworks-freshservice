import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class HandlingStatusInTaskComponent extends Component {
    @service store;

    get getAllStatusChoices() {
        return this.store.peekAll(`${this.moduleName}-task-field`).findBy('name', 'status').choices;
    }

    get currentStatusChoiceOption() {
        return this.getAllStatusChoices?.find(choice => this.currentModalTask.status === +choice.id);
    }

    get isStatusChoiceOptionDeleted() {
        return this.currentStatusChoiceOption?.choice_options?.deleted === "true";
    }
}
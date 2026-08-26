// TASKS SHOW MODAL
import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

import { PROJECT_DEFAULT_FIELDS_PROPERTY } from 'freshservice/constants/common/tasks';

export default class EntityDetailsTasksShowComponent extends Component {    
    @service intl;
    @service store;
    @service currentAccount;
    
    @tracked model = this.args.model;
    
    get taskFields (){
        return PROJECT_DEFAULT_FIELDS_PROPERTY;
    }

    get parentUrl() {
        return `/a/project_management/ws/${this.model.taskable_human_display_id}/tasks/${this.model.human_display_id}`
    }

    @action
    getFieldIcon(field) {
        return field.iconUrl;
    }

    @action
    getDateFormatType(taskField) {
        return !taskField.fieldOptions?.date_only ? 'dateTimeAtWithoutDayFormatted' : 'accountDateFormat';
    }
}

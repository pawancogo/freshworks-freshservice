import Controller from '@ember/controller';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { PEOPLE_VIEW } from 'freshservice/constants/workload';

export default class WorkloadIndexController extends Controller {

    @service router;
    @service moment;
    DEFAULT_DATE_NEXT = 7;
    queryParams = [
        'date', 'effort_view', 'page', 'entity_filters', 'filter', 'group_ids', 'user_ids', 'project_ids'
    ];
		effort_view = null;
		entity_filters = null;
    @tracked date = this.defaultDate;
    @tracked page = 1;
    @tracked filter = PEOPLE_VIEW;
    @tracked group_ids = null;
    @tracked user_ids = null;
    @tracked project_ids = null;

    get defaultDate() {
        let date = this.moment.moment().startOf('week').add(1, 'days');
        return `${date.locale('en').format('YYYY-MM-DD')},${date.add(this.DEFAULT_DATE_NEXT, 'days').locale('en').format('YYYY-MM-DD')}`
    }

    get breadcrumbs() {
        return [
            {
                title: this.intl.t('fs.workload.title'),
                testId: 'workload-title'
            }
        ];
    }


    @action
    resetFilter(queryParams) {
        this.router.transitionTo('workload.index', queryParams);
    }

}

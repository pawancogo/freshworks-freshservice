import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { run } from '@ember/runloop';

export default class ModuleItamCommonAssetListViewSidePane extends Component {
    @service currentUser;

    @tracked filtersListLoaded = false;
    @tracked dataLoaded = false;

    @reads('args.moduleConfig.module') module;

    constructor() {
        super(...arguments);

        // workaround since we are using a common component view-list which utilizes this data during component init
        this.currentUser.setStarredViews({ [`starred_${this.module}_filters`] : []}, this.module);
        // to trigger the did-update hook after component render, 
        // can be removed after fetching views via API since there will be delay when fetching views from API
        run.next(() => {
            this.dataLoaded = true;
            this.filtersListLoaded = true;
        });
    }
}

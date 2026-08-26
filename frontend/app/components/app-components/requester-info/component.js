import Component from "@glimmer/component";
import ENV from 'freshservice/config/environment';

import { tracked } from "@glimmer/tracking";
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { URLS } from 'freshservice/constants/app-constants';
import { REQ_INFO, WIDGET_ID_BY_NAME, REQ_INFO_APPS, CRM_APPS } from 'freshservice/constants/widgets-sidebar/tickets/details';
import { A } from "@ember/array";
import { crmAppsEnum } from 'freshservice/constants/mkp-integrations/salesforce';
import { addListener, removeListener } from '@ember/object/events';
import { OFFICE365 } from 'freshservice/constants/widgets-sidebar/common';
import extendForMSP from 'freshservice/decorators/extend-for-msp';

export default class RequesterInfo extends Component {
    @service store;
    @service intl;
    @service fetch;
    @service currentUser;
    @service currentAccount;
    @service marketplaceAdapter;
    @service widgetsSidebar;
    @service nativeIntegration;
    @service flashMessages;
    @service v1Api;
    @service router;

    @tracked user = null;
    @tracked requesterWidgetOpened = false;
    @tracked arrow = "chevron-down";
    @tracked viewText = null;
    @tracked isOfficeCalendarInstalled = false;
    
    @tracked selectedApp = crmAppsEnum.freshservice;
    @tracked salesforceFields = A([]);
    @tracked apps = A([crmAppsEnum.freshservice]);

    reqInfoTitle = ENV.APP.mspEnabled ? this.intl.t('fs.common.contact_info') : this.intl.t('fs.common.requester_info');

    constructor() {
        super(...arguments);
		this.updateUser();
        this.toggleViewText.perform();

         //if installed apps present, will call updateInstalledApps fn
        this.nativeIntegration.installedApps && this.updateInstalledApps();
        this.subscribeToWidgetsService();
    }

    @action
    subscribeToWidgetsService() {
        addListener(this.widgetsSidebar, `${REQ_INFO}Trigger`, this.openReqInfo);
    }

    get requesterInfoWidgetId() {
        return WIDGET_ID_BY_NAME[REQ_INFO];
    }

	get ticketModel() {
		return this.args.ticketModel;
	}

	get user(){
		return this.ticketModel.requester;
	}

    @action
    openReqInfo(widgetId) {
        this.widgetsSidebar.scrollToWidget(this.requesterInfoWidgetId, false);
        // Apps that renders inside view more of freshservice(default)
        let triggerViewMore = true;
        if((REQ_INFO_APPS.includes(widgetId))) {
            this.selectedApp = crmAppsEnum.freshservice;
        } else if (this.selectedApp !== widgetId && CRM_APPS.includes(widgetId)) {
            this.selectedApp = widgetId;
        } else {
            triggerViewMore = false;
        }
        // Trigger view more if needed.
        if(!this.freshserviceSelected && triggerViewMore && !this.requesterWidgetOpened) {
            this.requesterWidgetOpened = true;
            this.arrow = "chevron-up";
            this.toggleViewText.perform();
        }
    }

    @task(function* () {
        if (this.requesterWidgetOpened) {
            this.viewText = yield this.intl.t('fs.common.view_less');
        }
        else {
            this.viewText = yield this.intl.t('fs.common.view_more');
        }
    }) toggleViewText;

	@extendForMSP()
	get profileLink() {
		return this.intl.formatMessage(URLS.USER_PROFILE_URL, {user: this.user.id});
	}

	@action
	updateUser(){
        this.user = this.ticketModel.requester;
	}

    get salesforceSelected() {
        return this.selectedApp === crmAppsEnum.salesforce;
    }

    get freshserviceSelected() {
        return this.selectedApp === crmAppsEnum.freshservice;
    }

    @action
    toggleWidgetState() {
        this.requesterWidgetOpened = this.requesterWidgetOpened ? false : true;
        this.arrow = this.requesterWidgetOpened ? "chevron-up" : "chevron-down";
        this.toggleViewText.perform();
    }

    showViewMore() {
        this.requesterWidgetOpened = true;
        this.arrow = this.requesterWidgetOpened ? "chevron-up" : "chevron-down";
        this.toggleViewText.perform();
    }

    @action
    updateInstalledApps() {
        this.isOfficeCalendarInstalled = this.nativeIntegration.isAppInstalled(OFFICE365);
        let salesforceInstalled = this.nativeIntegration.isAppInstalled(crmAppsEnum.salesforce);
        if(salesforceInstalled) {
            this.apps = [...this.apps, crmAppsEnum.salesforce];
        }
    }
    
    @action
    setSelectedOption(label, dropdown) {
        if (this.selectedApp === label) return; // option already selected;

        this.selectedApp = label;
        dropdown.actions.close();
        this.showViewMore();
    }

    @action
    setSalesforceFields(fields) {
        this.salesforceFields = fields;
    }

    @action
    unsubscribeFromWidgetsService() {
        if (!(this.widgetsSidebar.isDestroyed || this.widgetsSidebar.isDestroying)) {
            removeListener(this.widgetsSidebar, `${REQ_INFO}Trigger`, this.openReqInfo);
        }
    }

    willDestroy() {
        super.willDestroy(...arguments);
        this.unsubscribeFromWidgetsService();
    }
}

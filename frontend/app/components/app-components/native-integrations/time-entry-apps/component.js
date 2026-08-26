import Component from '@glimmer/component';
import { set } from '@ember/object';
import { inject as service } from "@ember/service";
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { TIME_ENTRY_ACTIONS } from 'freshservice/constants/mkp-integrations/time-entry-apps/common';
import { TIMESHEET_APPS } from 'freshservice/constants/mkp-integrations/time-entry-apps/common';
import { task } from 'ember-concurrency';

const scrollIntoView = (el, delay = 200) => setTimeout(() => el?.scrollIntoView({ block: 'nearest' }), delay);

export default class NativeIntegrationsTimeEntryAppsComponent extends Component {
    model = null;

    @service store;
    @service('native-integration') nativeAppService;

    @tracked timerEntryApps = [];

    constructor() {
        super(...arguments);
        this.loadAppData.perform();
    }

    @action
    handleListItemClick(...params) {
        const [itemIdx=-1, event] = params;
        set(this.timerEntryApps[itemIdx].config, 'checked', !this.timerEntryApps[itemIdx].config.checked);
        scrollIntoView(event?.currentTarget?.parentNode);
    }

    appWidgetData = async (app_name) => {
        try {
            const { model = {}, moduleId = -1 } = this.args;
            const { widget_data = {} } = await this.nativeAppService.getIntegratedResourcesData(app_name, moduleId, model.id);
            return widget_data;
        } catch (e) {
            return {};
        }
    }

    isChecked = async (appName) => {
        const { timeEntryModel = {}, actionType = null } = this.args ?? {};
        if (!actionType) {
            return false;
        }
        const { app_info: appInfo = {} } = await this.appWidgetData(appName);
        const integratedResources = appInfo?.integrated_resources ?? [];
        if (integratedResources.length) {
            return integratedResources.filter(resource => resource.local_integratable_id === +timeEntryModel?.id)?.length;
        } else {
            return false;
        }
    }

    @task((function* () {
        const nativeApps = this.args?.nativeApps ?? [];
				let apps = [];
				let appName = null;

        for (appName of nativeApps) {
            /*filter time related entry apps*/
            if (TIMESHEET_APPS[appName]) {
                let isChecked = false;
                let enable = false;
                if (this.args?.actionType === TIME_ENTRY_ACTIONS.add) {
                    isChecked = true;
                    enable = true;
                } else if(this.args?.actionType === TIME_ENTRY_ACTIONS.edit) {
                    isChecked = yield this.isChecked(appName);
                    /* edit remote time entry only applicabe for quickbooks in edit form */
                    enable = isChecked ? appName === 'quickbooks' : true;
                }
                apps.push({
                    appName,
                    displayName: TIMESHEET_APPS[appName].name,
                    config: {
                        enable: enable,
                        checked: isChecked
                    },
                    component: TIMESHEET_APPS[appName].component,
                    image: TIMESHEET_APPS[appName].imagePath
                })
            }
        }
        set(this, 'timerEntryApps', [...apps]);
    })) loadAppData;
}

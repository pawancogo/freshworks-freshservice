import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { task, all, timeout } from 'ember-concurrency';
import { action, set } from '@ember/object';
import { capitalize } from '@ember/string';
import { inject as service } from '@ember/service';
import moment from 'moment';
import { SUPPORT_ARTICLE_LINKS, URLS as AMS_URLS } from 'freshservice/constants/ams/common'
import TimeUtil from 'freshservice/utils/time-util';
import { HTTP_DEBUG_LOGS_SUCCESS_STATUS_CODES } from 'freshservice/constants/ams/integration';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { ALERT_ACTIVITIES_UTILS, AMS_UTILS } from 'freshservice/utils/ams-utils';
import { INTEGRATION_TOOL_LOGO_PATHS } from 'freshservice/constants/itom';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import JSONtoQueryString from 'freshservice/utils/json-to-querystring';
import { jsonStringify } from "freshservice/utils/common";

const FILTER_DEBOUNCE_MS = 350;
export default class AdminItomAlertIntegrationActivity extends Component {

    integrationRoutes = EMBER_ROUTES.alert_integration;
    integrationToolLogoPaths = INTEGRATION_TOOL_LOGO_PATHS;
    wsUrlPrefix = null;
    debugLogsQueryParams = { cursor: [], workspace_id: null };
    selectedFilterChoice = null;

    @service fetch;
    @service flashMessages;
    @service intl;
    @service dateTimeFormats;
    @service moment;
    @service currentAccount;
    @service('alert-integration') integrationService;

    @tracked activityLogs = A([]);
    @tracked sourcesList;
    @tracked isActivitiesToBeLazyLoad = false;
    @tracked integrationsForFilterChoices = A([]);
    @tracked isFilterApplied = false;

    get isFilterDisabled() {
        return this.initTask.isRunning || (!this.selectedFilterChoice && !this.activityLogs.length)
    }

    get isTasksRunning() {
        return this.initTask.isRunning || this.debugLogsTask.isRunning
    }

    // fetch activities list from api
    @(task(function* () {
        this.debugLogsQueryParams.cursor = jsonStringify(this.debugLogsQueryParams.cursor);
        // Getting the workspace id from the given workspace url
        this.debugLogsQueryParams.workspace_id = /ws\/(.*)\//.exec(this.wsUrlPrefix)?.[1]
        const params = JSONtoQueryString(this.debugLogsQueryParams);
        const url = `${this.wsUrlPrefix}${AMS_URLS.ALERT_DEBUG_LOGS}?${params}`
        return yield this.fetch.request(url).catch(() => {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        });
    }).drop()) fetchActivityLogs;

    @(task(function* () {
        const [sources, activityLogs] = yield all([
            this.integrationService.getSourceList.perform(),
            this.fetchActivityLogs.perform()
        ])
        this.sourcesList = sources;
        if(sources.length) {
            this.processActivitiesResponse(activityLogs);
        }
    }).drop()) initTask;

    @(task(function* () {
        const activityLogsResponse = yield this.fetchActivityLogs.perform();
        this.processActivitiesResponse(activityLogsResponse);
    }).drop()) debugLogsTask;

    @(task(function* () {
        const response = yield this.integrationService.getIntegrationList.perform({ page: 1, per_page: 30 }).catch(() => {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'))
        })
        this.integrationsForFilterChoices = response.map(({ id, name }) => ({ id, value: name }))
    }).drop()) getDefaultFilterOptions;

    @(task(function* (searchInput) {
        if(searchInput.length > 0) {
            yield timeout(FILTER_DEBOUNCE_MS);
            const integrationsAutoCompleteUrl = `${AMS_URLS.AMS_FILTER_INTEGRATIONS_AUTOCOMPLETE}?q=${searchInput}`
            const response = yield this.fetch.request(integrationsAutoCompleteUrl);
            return response.integrations;
        }
    }).restartable()) fetchFilterOptions;

    formatActivities(activities) {
        let eventsDateArr = this.groupByDay(activities);
        let eventsArr = AMS_UTILS.createActivity.call(this, eventsDateArr, this.activityLogs);
        return eventsArr;
    }
    getSourceById(id) {
        return this.sourcesList.find(source => +source.id === id) ?? {};
    }
    getContent(activity) {
        let actFn = ALERT_ACTIVITIES_UTILS[activity.type];
        return actFn ? actFn.call(this, activity) : {
            data: capitalize(activity.type.replaceAll('_', ' '))
        };
    }
    groupByDay(activities = []) {
        let activitiesGroupByDay = {};
        activities.forEach((activity) => {
            const logDetails = `fs.ams.admin.alert_integration.activities.log_activities.${activity.http_status_code}`;
            const dateTS = (new Date(activity.timestamp)).setHours(0, 0, 0, 0);
            const {
                uiComponent
            } = this.getContent(activity);
            const logTitle = this.intl.t(`${logDetails}.title`);
            const logDescription = this.intl.t(`${logDetails}.description`);
            const source = this.getSourceById(activity.source_id);
            const activityLabel = TimeUtil.formatDate(activity.timestamp, this.dateTimeFormats.getFormat['timeWithHourMin'], this.moment);
            const activityTimestamp = activity.timestamp;
            let componentData = {
                name: activity.integration_name,
                supportLink: SUPPORT_ARTICLE_LINKS.INTEGRATION_STEP4[source.icon],
                status: logTitle,
                id: activity.integration_id,
                hasError: HTTP_DEBUG_LOGS_SUCCESS_STATUS_CODES.includes(activity.http_status_code),
            }
            if(componentData.hasError) {
                componentData['error'] = {
                    title: logTitle,
                    description: logDescription
                };
            } else {
                componentData['description'] = logDescription;
            }
            const activityItem = {
                label: activityLabel,
                timestamp: activityTimestamp,
                actor: {
                    img: {
                        additionalClasses: source.isCustomTool ? 'custom-tool' : '',
                        image_url: this.integrationToolLogoPaths[source.icon],
                    },
                },
                description: {
                    uiComponent: uiComponent,
                    content: componentData
                }
            }
            activitiesGroupByDay[dateTS] ? activitiesGroupByDay[dateTS].push(activityItem) : (activitiesGroupByDay[dateTS] = [activityItem]);
        });
        return activitiesGroupByDay;
    }
    processActivitiesResponse(response) {
        this.isActivitiesToBeLazyLoad = this.activityLogs.length + response?.results?.length < response?.total;
        this.debugLogsQueryParams['cursor'] = response.cursor;
        if(response?.results.length > 0) {
            let formattedResponse = response.results.map((record) => {
                const {
                    payload
                } = record;
                const modelProps = payload?.model_properties;
                const {
                    source_id
                } = modelProps?.meta?.length > 0 && JSON.parse(modelProps?.meta);
                return {
                    type: 'debug_logs',
                    source_id: source_id,
                    integration_id: modelProps?.id,
                    integration_name: modelProps?.name,
                    timestamp: moment.unix(payload?.action_epoch),
                    http_status_code: modelProps?.code
                }
            })
            let activitiesArr = this.formatActivities(formattedResponse);
            this.activityLogs = [...this.activityLogs, ...activitiesArr];
        }
    }
    implementFilters() {
        this.activityLogs = [];
        this.debugLogsQueryParams['cursor'] = [];
        this.debugLogsTask.perform();
    }

    @action
    loadMoreActivities() {
        this.debugLogsTask.perform();
    }
    
    @action didInsert() {
        this.wsUrlPrefix = workspaceUrlPrefix();
        this.initTask.perform();
    }
    
    @action
    getDefaultoptionsList() {
        if(!this.integrationsForFilterChoices.length)
            this.getDefaultFilterOptions.perform()
    }
    
    @action
    onUpdateFilterChoiceSelection(filterChoice) {
        set(this, 'selectedFilterChoice', filterChoice);
    }
    
    @action
    clearFilter() {
        set(this, 'selectedFilterChoice', null);
        if(this.isFilterApplied) {
            this.debugLogsQueryParams['model_id'] = null;
            this.isFilterApplied = false;
            this.implementFilters()
        }
    }
    
    @action
    applyFilters() {
        if(this.selectedFilterChoice) {
            this.debugLogsQueryParams['model_id'] = this.selectedFilterChoice.id;
            this.isFilterApplied = true;
        }
        this.implementFilters()
    }
}
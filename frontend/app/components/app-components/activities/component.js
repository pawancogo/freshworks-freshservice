import Component from '@glimmer/component';
import moment from 'moment';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { task, timeout } from 'ember-concurrency';
import InfinityModel from 'ember-infinity/lib/infinity-model';

import { RESTORE_TIMEOUT } from 'freshservice/constants/common/tasks';
import { ACTIVITY_MODEL, DATE_FORMAT_FOR_LOGIC } from 'freshservice/constants/activities';
import { FEATURE_DOWNGRADE_CODE } from 'freshservice/constants/app-constants';
import getCmdKey from 'ember-keyboard/utils/get-cmd-key';

const ExtendedInfinityModel = InfinityModel.extend({
    canLoadMore: true,
    afterInfinityModel(activities) {
        if(this.extraParams.alwaysLoadMore) {
            this.set('canLoadMore', true);
        } else {
            let loadedNewActivities = activities.get('length') > 0;
            this.set('canLoadMore', loadedNewActivities);
        }
    }
})

const perPageDefault = 30;

/**
 * @param '@showLoadingAlways'
 * @description in ticket/problem module hypertrail api for activities have inconsitenst pagination response, so handling
 * loading and pagination with this flag.
 *
 */
export default class AppComponentsActivitiesComponent extends Component {
    @service currentUser;
    @service flashMessages;
    @service intl;
    @service infinity;
    @service emberInfinityCustomStore;
    @service fetch;
    @service router;
    @service currentAccount;
    @service ('profile-avatar') avatarService;
    @service urlFactory;

    @tracked sinceId = null;
    @tracked nextPageToken = null;
    @tracked groupedActivities = null;
    @tracked activitiesInfinityModel = null;
    @tracked loadedNewActivities = [];
    @tracked showInfinityLoader = true;

    get modelToLoad() {
        return ACTIVITY_MODEL[this.activityForModule].modelName;
    }
    get nextPageParam() {
        return ACTIVITY_MODEL[this.activityForModule].nextPageParamName;
    }
    get today() {
        return moment().format(DATE_FORMAT_FOR_LOGIC);
    }
    get yesterday() {
        return moment().subtract(1, 'day').format(DATE_FORMAT_FOR_LOGIC);
    }
    get older() {
        return moment().subtract(2, 'day').format(DATE_FORMAT_FOR_LOGIC);
    }

    get modelUsed() {
        return this.args.modelUsed;
    }

    get groupByDate() {
        return this.args.groupByDate;
    }

    get perPage() {
        return this.args.perPage || perPageDefault;
    }

    get activityForModule() {
        return this.args.activityForModule;
    }

    get isHypertrailActivities() {
        return this.args.isHypertrailActivities || false;
    }

    get hasAutoRefresh() {
        return this.args.hasAutoRefresh || false;
    }

    get hasExport() {
        return this.args.hasExport || false;
    }

    get allFeatureEnabled() {
        return {
            'isEmberProblemDetailEnabled': this.activityForModule === 'dashboard',
            'isEmberChangeDetailEnabled': this.activityForModule === 'dashboard'
        }
    }

    /**
     * Generates a link for the given actor using the urlFactory service
     * @param {Object} actor - The actor object with id and is_agent properties
     * @returns {string} The generated link URL
     */
    getActorLink(actor) {
        return this.urlFactory.getUserLink(
            actor?.id,                           // userId
            this.args.modelUsed?.workspaceId,   // workspaceId
            actor?.is_agent                      // isHelpdeskAgent
        );
    }

    get customApiOptions() {
        return this.args.customApiOptions || {};
    }

    get nextPageTokenAttribute() {
        return this.customApiOptions.nextPageTokenAttribute || 'next_page_url';
    }

    constructor() {
        super(...arguments);
        this.loadActivitiesModel.perform();

        if(this.hasAutoRefresh) {
            this.startRefreshCounter.perform();
        }
    }

    @(task(function * () {
        let response,
            activities = [];

        response = yield this.makeApiCall();
        activities = response?.activities;

        if (this.isHypertrailActivities) {
          this.setNextPageToken(response?.[this.nextPageTokenAttribute]);

          // If activities are not present, we make api call recusively
          // until a page with activity is found or next page token is not found.
          if(!activities?.length) {
            response = yield this.loadHypertrailActivities();
            activities = response?.activities;
          }
        }

        if(response?.activities?.length) {
          this.groupedActivities = this.transformActivities(activities);

          this.emberInfinityCustomStore.flushRecords(this.modelToLoad);
          this.emberInfinityCustomStore.pushRecords(this.modelToLoad, activities, this.isHypertrailActivities);

          let activitiesInfinityModel = yield this.infinity.model(
              this.modelToLoad, {
                  perPage: this.perPage || 30,
                  store: this.emberInfinityCustomStore,
                  alwaysLoadMore: this.args.showLoadingAlways
              }, ExtendedInfinityModel);

          this.activitiesInfinityModel = activitiesInfinityModel;

          if(this.hasAutoRefresh) {
              this.sinceId = this.activitiesInfinityModel.firstObject.id;
          }
        }
    }).restartable()) loadActivitiesModel;

    @(task(function * () {
        while(true) {
            yield timeout(ACTIVITY_MODEL[this.activityForModule].refreshInterval);
            if(this.sinceId) {
                let response = yield this.makeApiCall({since_id: this.sinceId});
                this.loadedNewActivities = response.activities;
            }
        }
    }).drop()) startRefreshCounter;

    @(task(function * (activity) {
        let { image_url } = yield this.avatarService.getAvatarUrl(activity.actor.id);
        return image_url;
    }).enqueue()) getAvatarUrl

    transformActivities(activities) {
        if(this.groupByDate) {
            let groupActivities = activities.reduce((group, activity) => {
                let currKey = moment(activity.created_at).format(DATE_FORMAT_FOR_LOGIC);

                if(this.isHypertrailActivities && activity.actor.id) {
                    this.setAvatarUrlForEachActivity(activity);
                    // Pre-compute actor link URL
                    activity.actor.linkUrl = this.getActorLink(activity.actor);
                }

                if(!group[currKey]) group[currKey] = [];

                group[currKey].push(activity);
                return group;
            }, this.getTransformationObject())

            return groupActivities;

        } else {
            let groupActivities = activities.reduce((group, activity) => {
                let currKey = moment(activity.performed_at).format(DATE_FORMAT_FOR_LOGIC);

                if(this.isHypertrailActivities && activity.actor.id) {
                    this.setAvatarUrlForEachActivity(activity);
                    // Pre-compute actor link URL
                    activity.actor.linkUrl = this.getActorLink(activity.actor);
                }

                if(group[currKey]) {
                    group[currKey].push(activity);
                } else {
                    group[this.older].push(activity);
                }
                return group;
            }, this.getTransformationObject())

            return groupActivities;
        }
    }

    setAvatarUrlForEachActivity(activity) {
        set(activity.actor, 'imageFetchTask', this.getAvatarUrl.perform(activity));
        activity.actor.imageFetchTask.then((resp => {
            set(activity.actor, 'avatar_url', resp);
        }));
    }

    setNextPageToken(urlOrToken) {
        if(urlOrToken?.fs_parseQuery) {
            this.nextPageToken = urlOrToken.fs_parseQuery()[this.nextPageParam] || urlOrToken;
        } else {
            this.nextPageToken = null;
        }
    }

    getTransformationObject() {
        if(this.groupByDate) {
            return {};
        } else {
            let obj = {};
            obj[this.today] = [];
            obj[this.yesterday] = [];
            obj[this.older] = [];
            return obj;
        }
    }

    mergeActivities(oldActiGroup, newActiGroup, toPrepend = false) {
        let mergedObj = oldActiGroup;
        let key;
        for (key in newActiGroup) {
            if(mergedObj[key]) {
                if(toPrepend) {
                    mergedObj[key] = [...newActiGroup[key], ...oldActiGroup[key]]
                } else {
                    mergedObj[key] = [...oldActiGroup[key], ...newActiGroup[key]];
                }
            } else {
                mergedObj[key] = newActiGroup[key];
            }
        }
        return mergedObj;
    }

    async makeApiCall(options) {
        let response;

        if(this.modelUsed) {
            response = await this.modelUsed.fetchAllActivities(options);
            return response;
        }

        response = await this.fetchAllActivities(options);
        return response;
    }

    async fetchAllActivities(options = {}) {
        const queryParams = new URLSearchParams(options).toString();
        const requestURL = ACTIVITY_MODEL[this.activityForModule]?.requestURL || this.customApiOptions?.requestURL;
        const url = `${requestURL}${queryParams ? `?${queryParams}`: ''}`;

        let data = await this.fetch.request(url, {
            method: 'GET'
        }, null, this.customApiOptions.module).catch((err) => {
            let errorKey = 'fs.errors.something_went_wrong';
            if(err.code === FEATURE_DOWNGRADE_CODE) {
                errorKey = 'fs.errors.not_allowed';
                this.router.transitionTo('dashboard.index');
            }
            this.flashMessages.danger(this.intl.t(errorKey), { timeout: RESTORE_TIMEOUT });
        });

        return data;
    }

    async loadHypertrailActivities(activitiesModel) {
      if(!this.nextPageToken) {
        if(activitiesModel) {
          this.infinity.infinityLoad(activitiesModel);
        }
        if (this.args.showLoadingAlways) {
            this.showInfinityLoader = false;
        }
        return;
      }

      const params = {
        [this.nextPageParam]: this.nextPageToken,
      };
      var response = await this.makeApiCall(params);
      var activities = response?.activities

      this.setNextPageToken(response?.[this.nextPageTokenAttribute]);

      // if next page url was not found response will be undefined and will stop the recursion
      if(response && !activities?.length) {
        response = await this.loadHypertrailActivities(activitiesModel);
        activities = response?.activities;
      }
      return response
    }

    @action
    async loadMoreActivities(activitiesModel) {
        let response, activities = [];

        if(this.isHypertrailActivities) {
          response = await this.loadHypertrailActivities(activitiesModel)
          if(!response) return
        } else {
          const params = {
              [this.nextPageParam]: activitiesModel.lastObject.id
          };
          response = await this.makeApiCall(params);
        }
        activities = response.activities;
        this.emberInfinityCustomStore.pushRecords(this.modelToLoad, activities, this.isHypertrailActivities);
        this.infinity.infinityLoad(activitiesModel);
        this.groupedActivities = this.mergeActivities(this.groupedActivities,this.transformActivities(activities));
    }

    @action
    registerActivityTimelineClick(element) {
        element.addEventListener('click', (e) => {
            if (e.target.tagName.toLowerCase() === 'a') {
                const activityTransitionType = e.target.getAttribute('data-activity-transition-type');
                const activityTransitionId = e.target.getAttribute('data-activity-transition-id');
                if (activityTransitionType && activityTransitionId && this.args.performActivityTransition) {
                    this.args.performActivityTransition(activityTransitionType, activityTransitionId)
                }
            }
        })
    }

    @action
    prependActivities() {
        this.groupedActivities = this.mergeActivities(this.groupedActivities, this.transformActivities(this.loadedNewActivities), true);
        this.sinceId = this.loadedNewActivities[0].id;
        this.emberInfinityCustomStore.pushRecords(this.modelToLoad, this.loadedNewActivities, this.isHypertrailActivities);
        this.infinity.infinityLoad(this.activitiesInfinityModel);
        this.loadedNewActivities = [];
        window.document.querySelector(".timeline-container").scroll(0,0);
    }

    @action
    exportActivities() {
        const customExportMessage = this.customApiOptions.exportToastMessage;
        let messageDraft = customExportMessage || this.intl.t('fs.activities.export_success', {displayID: this.modelUsed.humanDisplayId});

        const exportURL = ACTIVITY_MODEL[this.activityForModule]?.exportURL?.replace(":id", this.modelUsed.id); 
        const url = this.customApiOptions.exportURL || exportURL;

        this.fetch.request(url, {
            method: "GET"
        }, null, this.customApiOptions.module).then(() => {
            this.flashMessages.info(messageDraft, { timeout: RESTORE_TIMEOUT });
        }).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'), { timeout: RESTORE_TIMEOUT });
        });
    }

    @action
    registerClickInterceptor(elem) {
        const transitionTo = (emberTransition) => {
            const { name, models, options} = JSON.parse(emberTransition);
            if (options) {
                this.router.transitionTo(name, models, options);
            } else {
                this.router.transitionTo(name, models);
            }
        }

        elem.addEventListener('click', (e) => {
            if (e.target.tagName.toLowerCase() === 'a' && e.target.dataset.emberTransition) {
                e.preventDefault();
                e.stopPropagation();
                if (e[`${getCmdKey()}Key`]) {
                    window.open(e.target.href, "_blank")
                } else {
                    transitionTo(e.target.dataset.emberTransition)
                }
            }
        })
    }
}

import Component from "@glimmer/component";

import { A } from '@ember/array';
import { action } from '@ember/object';
import { task } from "ember-concurrency";
import { tracked } from "@glimmer/tracking";
import { inject as service } from "@ember/service";
import { capitalize } from "@ember/string";
import TimeUtil from 'freshservice/utils/time-util';
import { AMS_UTILS, ALERT_ACTIVITIES_UTILS } from 'freshservice/utils/ams-utils';
import { FREDDY } from "freshservice/constants/app-constants";
import { URLS as AMS_URLS } from 'freshservice/constants/ams/common'
import { ACTIVITIES_PER_PAGE, ALERT_ACTIVITY_ACTOR_TYPES } from 'freshservice/constants/ams/details';
import { EMBER_MODULE_URLS } from "freshservice/utils/common";

export default class ModuleAmsDetailsAlertActivitiesComponent extends Component {
  @service intl;
  @service fetch;
  @service moment;
  @service flashMessages;
  @service dateTimeFormats;
  @service agentsGroups;
  @service currentAccount;
  @service store;

  @tracked paginateActivities =  false;
  @tracked activities = A([]);
  @tracked currentPage = 1;

  perPage = ACTIVITIES_PER_PAGE;

  get options() {
    return {
      moduleUrls: EMBER_MODULE_URLS
    }
  }
  constructor() {
    super(...arguments);
    this.fetchActivities.perform();
  }

  @(task(function* (page=1) {
    let url = this.intl.formatMessage(AMS_URLS.ALERT_ACTIVITIES, {alert_id: this.args.alert.id, page, per_page: this.perPage});

    if(page > 1 && this.startToken){
      url = `${url}&start_token=${this.startToken}`;
    }

    let response = yield this.fetch.request(url, {}, false).catch(() => {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    });
    this.startToken = response.meta.start_token;
    this.paginateActivities  = !!response.meta.start_token;
    let eventsArr = yield this.formatActivities(response.activities);
    this.activities = [...this.activities, ...eventsArr]
  }).drop()) fetchActivities;

  @(task(function* (activities) {
    let forgottenUserIds = new Set();
    activities.forEach(activity => {
      const agentData = this.agentsGroups.getAgent(activity.actor.id);
      if(agentData === null) {
        forgottenUserIds.add(activity.actor.id);
      }
      if(activity.type == 'alert_automator_execution') {
        activity.child_actions?.forEach(childAction => {
          const emailTo = childAction.meta_info?.send_email?.email_to;
          if(emailTo?.user_ids?.length) {
            emailTo.user_ids.forEach(userId => {
              forgottenUserIds.add(userId);
            });
          }
        })
      }
    });

    yield this.agentsGroups.getForgottenUsers.perform([...forgottenUserIds]);
  }).drop()) loadForgottenUser;

  // Normalise the response to UI Timeline component
  async formatActivities(activities) {
    await this.loadForgottenUser.perform(activities);
    let eventsDateArr = await this.groupByDay(activities);
    let eventsArr = AMS_UTILS.createActivity.call(this,eventsDateArr,this.activities);
    return eventsArr;
  }

  async groupByDay(activities=[]) {
    let groupByDay = {};
    let activity = null;
    for(activity of activities){
      let dateTS = (new Date(activity.timestamp)).setHours(0,0,0,0);
      let contentObj = this.getContent(activity);
      const agentData = this.agentsGroups.getAgent(activity.actor.id);
      if(agentData?.name) {
        activity.actor = {...activity.actor, name: agentData.name};
      } else if(agentData === null) {
        const userData = this.store.peekRecord('user', activity.actor.id);
        activity.actor = {...activity.actor, name: userData.name};
      }
      //TODO: Update the Agent Name if name is updated. This need to done once agents
      let obj = {
                label: TimeUtil.formatDate(activity.timestamp, this.dateTimeFormats.getFormat['timeWithHourMin'], this.moment),
                timestamp: activity.timestamp,
                actor: activity.actor,
                description: {title: AMS_UTILS.getUserTitle(activity.actor), uiComponent: contentObj.uiComponent, class: contentObj.class || '', content: contentObj.data }
              }
      if(activity.actor.type === ALERT_ACTIVITY_ACTOR_TYPES.AGENT){
        obj.actor.url = AMS_UTILS.getUrl(activity.actor);
        // Maintained the img url in a object to check the availablity in timeline template.
        let imgURL = await this.getAvatarUrl.perform(activity.actor.id);
        obj.actor.img = {image_url: imgURL};
      } 
      else if(activity.actor.type == ALERT_ACTIVITY_ACTOR_TYPES.FREDDY) {
        activity.actor.name = FREDDY;
        obj.description.title = AMS_UTILS.getUserTitle(activity.actor);
        obj.actor.icon = 'freddy';
      }
      else {
        obj.actor.icon = "settings"
      }
      groupByDay[dateTS] ? groupByDay[dateTS].push(obj): (groupByDay[dateTS] = [obj]);
    }
    return groupByDay;
  }


  //TODO: The Avatar URL fetching should be removed once handled inside in `<AppComponents::AvatarUser>`
  @(task(function* (userId) {
    return yield this.agentsGroups.getAvatarUrl.perform(userId);
  }).enqueue()) getAvatarUrl;

  getContent(activity) {
    let actFn = ALERT_ACTIVITIES_UTILS[activity.type];
    return actFn ? actFn.call(this, activity, this.options) : {data: capitalize(activity.type.replaceAll("_", " "))};
  }

  @action
  loadMoreActivities() {
    this.fetchActivities.perform(this.currentPage + 1);
  }
}

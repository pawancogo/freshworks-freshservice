import Service, { inject as service } from '@ember/service';
import { set } from "@ember/object";
import { A } from '@ember/array';
import { loc } from '@ember/string';
import { task } from 'ember-concurrency';
import SCHEDULE_CONSTANTS from 'freshservice/constants/admin/itom/oncall-schedules';
import TimeUtil from 'freshservice/utils/time-util';
import { ROSTER_TYPE_MAP } from 'freshservice/constants/admin/itom/shift';

export default class OncallScheduleService extends Service {
	libPhoneNumberTaskInstance = null;
	isShiftListReload = false;
  reorderedListScheduleId = null;

  @service libphonenumber;
  @service fetch;
  @service currentUser;
  @service store;
  @service flashMessages;
  @service intl;
  @service dateTimeFormats;
  @service moment;
  @service agentsGroups;
  @service currentAccount;

  constructor() {
    super(...arguments);
    this.libPhoneNumberTaskInstance = this.libphonenumber.taskInstance;
  }

  get hasOncallFeature() {
    return this.currentAccount.hasFeature('oncall_scheduling');
  }

  get restrictBusinessAgents() {
    return true;
  }

  getSelectedAgents(shiftModel) {
    const overrideAgentList = [];
    const rosterMemberList = shiftModel.rosters.reduce((acc, rosterType) => {
      if (rosterType.shiftEventOverrides) {
        const shiftOverrideList = rosterType.shiftEventOverrides?.toArray();
        shiftOverrideList.forEach((shiftEvent) => {
          if (shiftEvent.action != 'DESTROY') {
            overrideAgentList.push(shiftEvent.user);
          }
        });
      }
      if (rosterType.shiftEvents?.length) {
        const shiftOverrideList = rosterType.shiftEvents;
        shiftOverrideList.forEach((shiftEvent) => {
          if (shiftEvent?.overridden) {
            const isAgentOverrideRemoved = this.checkOverrideAgentRemoved(rosterType.shiftEventOverrides?.toArray(), shiftEvent.user);
            if (!isAgentOverrideRemoved) overrideAgentList.push(shiftEvent.user);
          }
        });
      }
      acc.push(...rosterType.members.toArray());
      return acc;
    }, []);

    let agentList = A([...rosterMemberList, ...overrideAgentList]);

    agentList = agentList.map((agent) => {
      return agent.user || agent;
    });
    //Filtering only unique members from the array
    const flag = {};
    const uniqueAgentList = [];
    agentList.forEach((agent) => {
      if (agent.email && !flag[agent.email]) {
        flag[agent.email] = true;
        uniqueAgentList.push(agent);
      }
    });
    return uniqueAgentList;
  }

  checkOverrideAgentRemoved(shiftEventOverrides, agent) {
    let isRemoved = false;
    shiftEventOverrides.forEach((shiftEvent) => {
      if ((agent.email === shiftEvent.user.primaryEmail || agent.email === shiftEvent.user.email) && shiftEvent.action === 'DESTROY') {
        isRemoved = true;
      }
    });
    return isRemoved;
  }

  canScopeViewOncall(model) {
		return this.currentUser.hasScopedAbilities(['view_oncall'], model);
	}

  filterContactsBasedOnPermission(agents) {
    if (!this.canUpdateAgentContacts() && this.canUpdateRequesterContacts()) {
      agents = agents.filter(user => user.agent === false);
    } else if (this.canUpdateAgentContacts() && !this.canUpdateRequesterContacts()) {
      agents = agents.filter(user => user.agent === undefined || user.agent === true);
    } else if (!this.canUpdateAgentContacts() && !this.canUpdateRequesterContacts()) {
      agents = [];
    }
    return agents;
  }

  isValidUserContact(userObj) {
    let isValidWork = userObj?.phone ? this.libphonenumber.isPossiblePhoneNumber(userObj.phone) : false;
    let isValidMobile = userObj?.mobile ? this.libphonenumber.isPossiblePhoneNumber(userObj.mobile) : false;
    return isValidWork || isValidMobile;
  }

  isErrorInstanceOfParseError(error) {
    return this.libphonenumber.isErrorInstanceOfParseError(error);
  }

  updateContactInfo(shiftModel, updatedAgents) {
    shiftModel.rosters.forEach((rosterType) => {
      let rosterTypeMembers = rosterType.members.toArray();
      if (rosterTypeMembers.length) {
        rosterType.members = rosterTypeMembers.map((agent) => {
          if (agent.user) {
            agent.user = this.updateAgentDetails(agent.user, updatedAgents);
          }
          return agent;
        });
      }

      if (rosterType.shiftEventOverrides) {
        let shiftOverrideList = rosterType.shiftEventOverrides?.toArray();
        shiftOverrideList.forEach((shiftEvent) => {
          if (shiftEvent?.user) {
            shiftEvent.user = this.updateAgentDetails(shiftEvent.user, updatedAgents);
          }
        });
      }
      if (rosterType.shiftEvents?.length) {
        let shiftOverrideList = rosterType.shiftEvents;
        shiftOverrideList.forEach((shiftEvent) => {
          if (shiftEvent?.overridden) {
            shiftEvent.user = this.updateAgentDetails(shiftEvent.user, updatedAgents);
          }
        });
      }

    });
  }

  updateAgentDetails(agent, updatedAgents) {
    let isUserExist = updatedAgents.some((ele) => {
      if (ele.data.email === agent.email) {
        set(agent, 'phone', ele.data.phone);
        set(agent, 'mobile', ele.data.mobile);
        return true;
      }
      return false;
    });
    if (isUserExist) {
      this.setAgentInvalidIcon(agent);
    }
    return agent;
  }

  setAgentInvalidIcon(agent) {
    set(agent, 'invalidIcon', !this.isValidUserContact(agent) ? 'exclamation-circle' : '');
  }

  canUpdateAgentContacts() {
    return this.currentUser.hasAbility('manage_agents');
  }

  canUpdateRequesterContacts() {
    return this.currentUser.hasAbility('manage_contacts');
  }

	//TODO : Merge below two methods and move them to utility file
	downloadCsv(url) {
    let downloadableLink = document.createElement("a");
    downloadableLink.href = `${this.fetch.host}${url}`;
    downloadableLink.setAttribute("target", "_blank");
    downloadableLink.click();
  }

	downloadVCF(url) {
		let downloadableLink = document.createElement("a");
		downloadableLink.href = url;
		downloadableLink.setAttribute("target", "_blank");
		downloadableLink.click();
	}

  getAgentsToUpdate(agents) {
    return agents = agents.reduce((acc, agent) => {
      let phoneClone = (agent.phoneClone.ext || '') + (agent.phoneClone.number || '');
      let mobileClone = (agent.mobileClone.ext || '') + (agent.mobileClone.number || '');
      agent.mobile = agent.mobile === null ? '' : agent.mobile;
      agent.phone = agent.phone === null ? '' : agent.phone;
      if ((phoneClone !== agent.phone) || (mobileClone !== agent.mobile)) {
        let id = agent.product_user_id ? agent.product_user_id : agent.id;
        acc.push({ 'id': parseInt(id), 'email': agent.email, 'name': agent.name, 'phone': phoneClone, 'mobile': mobileClone });
      }
      return acc;
    }, []);
  }

  getInvalidShiftAgents(model) {
    let agents = this.getSelectedAgents(model);
    return agents.filter(agent => !(agent && this.isValidUserContact(agent)));
  }

  saveContacts(payload) {
    this.isShiftListReload = true;
    return this.fetch.request(SCHEDULE_CONSTANTS.URLS.UPDATE_AGENT_CONTACT, {
      method: 'PUT',
      body: payload
    }).catch((err) => {
      if (err.message) {
        this.flashMessages.danger(err.message);
      } else {
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      }
    });
  }

  updateAgentStore(response) {
    response.forEach((user) => {
      let agent = this.store.peekRecord('agent', user.data.id);
      if (agent) {
        agent.mobile = user.data.mobile;
        agent.phone = user.data.phone;
        this.store.pushPayload({ agents: agent });
      }
    });
  }

  getDateTimeFormat(event_date_time) {
    return TimeUtil.getAbsoluteDateTextWithoutSecs(event_date_time, this.moment, this.dateTimeFormats);
  }

  async getOncallNowRosterMembers(groupId) {
    if (this.agentsGroups.isRunning) {
      await this.agentsGroups.taskInstance.then(() => true);
    }
    let ocsScheduleId = this.agentsGroups.groups.find(group_id => groupId == group_id.id).ocsScheduleId;
    if (ocsScheduleId) {
      let shiftEvents = await this.getCurrentshiftEvents(ocsScheduleId);
      const rosterTypeMembers = {
        PRIMARY: { members: {} },
        SECONDARY: { members: {} },
        TERTIARY: { members: {} },
      };
      const flag = {
        PRIMARY: { members: {} },
        SECONDARY: { members: {} },
        TERTIARY: { members: {} },
      };
      const eventsWithProfileImage = await Promise.all(shiftEvents.map(async (event) => {
        return {
          ...event,
          image: await this.agentsGroups.getAvatarUrl.perform(event.user.product_user_id)
        }
      }));
      eventsWithProfileImage.forEach(event => {
        const eventStart = this.getDateTimeFormat(event.event_start_date_time);
        const eventEnd = this.getDateTimeFormat(event.event_end_date_time);
        const shiftsObj = {
            id: event.shift.id,
            name: event.shift.name,
            event_start_date_time: eventStart,
            event_end_date_time: eventEnd,
        };
        const rosterMembers = rosterTypeMembers[event.roster_type].members;
        if (!flag[event.roster_type]?.members[event.user.id]) {
          const memberObj = {
            user: event.user,
            user_id: event.user.id,
            imgURL: event.image,
            shifts: [shiftsObj],
          };
          rosterMembers[event.user.id] = memberObj;
          flag[event.roster_type].members[event.user.id] = true;
        } else {
          rosterMembers[event.user.id].shifts.push(shiftsObj);
        }
      })
      return rosterTypeMembers;
    }
    return null;
  }

  async getCurrentshiftEvents(scheduleId) {
    const urlPrefix = SCHEDULE_CONSTANTS.ONCALL_PATH.replace('{workspacePath}', '');
    const oncallUrl = loc(SCHEDULE_CONSTANTS.SHIFT.api.schedule, [scheduleId]);
    return await this.fetch.request(`${urlPrefix}${oncallUrl}`, {
      method: 'GET'
    }, false).then((res) => {
      return res.shift_events;
    });
  }

	getAccountMeta() {
		return this.fetch.request(SCHEDULE_CONSTANTS.ONCALL_ACCOUNT_META_API, {
      method: 'GET'
    }, false);
	}

	buildShiftRoster(shift) {
		const tempRosters = A([]);
		for(let key in ROSTER_TYPE_MAP) {
			const rosterModel = shift.rosters.find(roster => roster.get('rosterType') === ROSTER_TYPE_MAP[key]);
			if(rosterModel) {
				rosterModel.initialMembers = rosterModel.members.map(member => member.user.id);
				tempRosters.pushObject(rosterModel);
			} else {
				tempRosters.pushObject(this.store.createRecord('roster', { rosterType: ROSTER_TYPE_MAP[key] }));
			}
		}
		return tempRosters;
	}

	@(task(function* (currentPage, perPage, searchTerm) {
		let queryParams = { page: currentPage, page_size: perPage };
		if(searchTerm) {
			queryParams.query = searchTerm;
		}
		const scheduleList =  yield this.store.query('schedule', queryParams);
		if(scheduleList) {
			return scheduleList;
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
		}
	}).drop()) fetchScheduleList;

	@(task(function* (scheduleId) {
		const scheduleModel = yield this.store.findRecord('schedule', scheduleId, {reload: true}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
		});
		return scheduleModel;
	}).restartable()) fetchSchedule;

	@(task(function* (selectedShiftId, scheduleId) {
		const shiftModel  = this.store.peekRecord('shift', selectedShiftId);
		return yield shiftModel.destroyRecord({
			adapterOptions: {
				schedule_id: scheduleId,
				mode: 'delete'
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.oncall_schedule.shift.shift_delete_failure'));
		});
	}).drop()) deleteShift;

	@(task(function* (wsUrlPrefix, previewURL, previewParams, shiftModel) {
		delete shiftModel.escalation_path;
		const requestObject = {
			method: 'POST',
			body: shiftModel
		};
		return yield this.fetch.request(`${wsUrlPrefix}/${previewURL}${previewParams}`, requestObject, '', 'oncall').catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).drop()) fetchShiftEvents;
}

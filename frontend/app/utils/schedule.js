import { set } from "@ember/object";
import SCHEDULE_CONSTANTS from 'freshservice/constants/admin/itom/oncall-schedules';

const  getViewPayload = (json, record) => {     
    json = Object.assign({
        ...json,
        name: record?.name,
        description: record?.description,
        agent_group_id: record.agentGroupId,
        agent_group_name: record.agentGroupName,
    });
    return json;
}

const getShiftAllEvents = (rosters, shiftEvents = {}, setFlag = false) => {
    let rosterType = "";
    SCHEDULE_CONSTANTS.ROSTERS.forEach((rosterType) => {
        if(setFlag) {
            set(shiftEvents,rosterType,{});
        } else {
            shiftEvents[rosterType] = {};  
        }
    })
    rosters.forEach((roster) => {
        if(roster.id !== null) {
            rosterType = roster.rosterType || roster.roster_type;
            if(setFlag) {
                set(shiftEvents,rosterType,(roster.shiftEvents || roster.shift_events));
            } else {
                shiftEvents[rosterType] = roster.shiftEvents || roster.shift_events;
            }
        }
    });
    return shiftEvents;
}

const checkCustomCondition = (customCode, value) => value > SCHEDULE_CONSTANTS.CUSTOM_ROTATION_MAX_DURATION[customCode]; 

const removeShiftEventFromRoster = (roster, overrideModel, fromDate, toDate) => {
	return roster.shiftEventOverrides.filter((shiftEvent) => {
		return !(shiftEvent.action === 'CREATE' 
		&& shiftEvent.overrideFrom === overrideModel[fromDate]
		&& shiftEvent.overrideTo === overrideModel[toDate]
		&& shiftEvent.user.email === overrideModel.user.email)
	});	
}

export { getViewPayload, getShiftAllEvents, checkCustomCondition, removeShiftEventFromRoster};
import ApplicationSerializer from './application';
import { inject as service } from '@ember/service';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class ShiftSerializer extends ApplicationSerializer.extend(
	EmbeddedRecordsMixin
) {
	@service currentAccount;

	attrs = {
		rosters: {
			deserialize: 'records',
		}
	};

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		const { record, adapterOptions } = snapshot;
		const rosters = [];

		if (adapterOptions?.mode === 'edit') {
			record.rosters.forEach((ros) => {
				const changedAttr = ros.changedAttributes();

				//No need to check for shift event or rosterType change.
				delete changedAttr.shiftEvents;
				delete changedAttr.rosterType;

				//Populate the roster only if there is a change in roster members or change in roster attributes or shift event override
				const isMembersOrAttrChanged = (!!ros.initialMembers && !this.areRosterMembersEqual(ros.initialMembers, ros.members)) || !!Object.keys(changedAttr).length;
				if (isMembersOrAttrChanged || ros.shiftEventOverrides.length) {
					const changedRoster = this.populateRoster(ros);
					//If only override change is there and no other change then add "is_only_overridden_events"
					//since BE needs a key to distinguish whether roster computation is needed or not
					if(!isMembersOrAttrChanged && ros.shiftEventOverrides.length) {
						changedRoster.is_only_overridden_events = true;
					}
					rosters.push(changedRoster);
				}
			});
		} else {
			record.rosters.forEach((ros) => {
				if (ros.members.length) {
					const changedRoster = this.populateRoster(ros);
					rosters.push(changedRoster);
				}
			});
			delete json.escalation_path;
		}

		json = {
			...json,
			name: record?.name,
			timezone: record?.timezone,
			start_date: record?.startDate,
			end_date: record?.endDate,
			rosters: rosters,
		};

		return json;
	}

	/**
	 * Method to check if for a particular roster, any member is added or deleted or changed position.
	 * Based on that a boolean is returned.
	 * @param {*} initialMembers
	 * @param {*} newMembers
	 * @returns
	 */
	areRosterMembersEqual(initialMembers, newMembers) {
		if (initialMembers.length !== newMembers.length) {
			return false;
		}

		for (let i = 0; i < initialMembers.length; i++) {
			if (initialMembers[i] !== newMembers.objectAt(i).user.id) {
				return false;
			}
		}
		return true;
	}

	/**
	 * Create the complete roster object expected by BE
	 * @param {*} ros
	 * @returns
	 */
	//TODO:ITOM:OCS: Cleanup the method and add it in the relationship model configuration, FS-159831
	populateRoster(ros) {
		let roster = {
			roster_type: ros.rosterType,
			id: ros.id,
			rotation_type: ros.rotationType,
			hand_off_day: ros.handOffDay,
			hand_off_date: ros.handOffDate,
			custom_rotation_type: ros.customRotationType,
			custom_rotation_length: ros.customRotationLength || 0,
			shift_restriction_type: ros.shiftRestrictionType,
			members: [],
		};

		ros.members.forEach((mem) => {
			let member = {
				user: {
					name: mem.user.get('name'),
					email: mem.user.get('email'),
					product_user_id: mem.user.get('id'),
				},
				color_code: mem.colorCode,
				roster_type: mem.rosterType,
			};
			roster.members.push(member);
		});
		roster.shift_times = [];
		ros.shiftTimes.forEach((shiftTime) => {
			let shiftTimeModel = {
				start_day: shiftTime.startDay || null,
				end_day: shiftTime.endDay || null,
				start_time: shiftTime.startTime,
				end_time: shiftTime.endTime,
			};
			roster.shift_times.push(shiftTimeModel);
		});

		roster.shift_event_overrides = [];
		ros.shiftEventOverrides.toArray().forEach((override) => {
			let eventOverride = {
				id: override.event_id || 0,
				override_from: override.overrideFrom,
				override_to: override.overrideTo,
				action: override.action,
				user: {
					product_user_id: override.user.get('id'),
					name: override.user.get('name'),
				},
			};
			roster.shift_event_overrides.push(eventOverride);
		});

		return roster;
	}

	normalizeResponse(store, primaryModelClass, payload, id, requestName) {
		payload.shift.rosters.forEach((roster) => {
			roster.members.forEach((member) => {
				member.user.id = member.user.product_user_id;
			});
		});
		return super.normalizeResponse(store, primaryModelClass, payload, id, requestName);
	}
}

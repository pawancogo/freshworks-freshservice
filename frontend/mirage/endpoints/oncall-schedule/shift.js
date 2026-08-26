import Response from 'ember-cli-mirage/response';
import shiftReminderRoutes from './shift-reminders';

const ERRORS = {
	internalServerError: {
		message: 'Something went wrong',
		errors: [{ detail: { code: 'Internal server error' }, status: '500' }],
	},
	duplicateShiftNameError: {
		message: "One or more fields didn't meet the constraints",
		errors: [
			{
				detail: {
					code: 'ocs_duplicate_shift',
					field: 'shift',
					message:
						'Shift with the given name already exists in the same schedule',
				},
			},
		],
	},
};

export default function shiftRoutes(server) {
	server.post(
		'/api/_/oncall/ws/:id/schedules/:schedule_id/shifts',
		(schema, request) => {
			if (server.internalServerError) {
				return new Response(500, {}, ERRORS.internalServerError);
			}
			if (server.duplicateShiftNameError) {
				return new Response(500, {}, ERRORS.duplicateShiftNameError);
			}

			let jsonBody = JSON.parse(request.requestBody);

			let rosterRecords = [];
			jsonBody.rosters.forEach((roster) => {
				if (roster.members.length) {
					let memberRecords = [];
					roster.members.forEach((member) => {
						let userRecord = schema.create('user', {
							...member.user,
						});
						const mem = schema.create('member', {
							...member,
							user: userRecord,
						});
						memberRecords.push(mem);
					});
					const ros = schema.create('roster', {
						...roster,
						members: memberRecords,
					});
					rosterRecords.push(ros);
				}
			});
			return schema.create('shift', {
				...jsonBody,
				rosters: rosterRecords,
			});
		}
	);

	server.put(
		'/api/_/oncall/ws/:id/schedules/:schedule_id/shifts/:id',
		(schema, request) => {
			if (server.internalServerError) {
				return new Response(500, {}, ERRORS.internalServerError);
			}
			let payload = JSON.parse(request.requestBody);
			const shift = schema.shifts.find(request.params.id);
			payload.rosters.forEach((roster) => {
				if (roster.members.length) {
					roster.members.forEach((member) => {
						schema.update('user', member.user);
						schema.update('member', member);
					});
					schema.update('roster', roster);
				}
			});
			shift.update(payload);
			return shift;
		}
	);

	server.delete(
		'/api/_/oncall/ws/:id/schedules/:schedule_id/shifts/:id',
		(schema, request) => {
			if (server.internalServerError) {
				return new Response(500, {}, ERRORS.internalServerError);
			}
			const shift = schema.shifts.find(request.params.id);
			shift.destroy();
			return new Response(204, {}, {});
		}
	);

	server.post(
		'/api/_/oncall/ws/:wsId/schedules/:schedule_id/shifts/:id/preview',
		(schema, request) => {
			const shift = schema.shifts.find(request.params.id);
			let jsonBody = JSON.parse(request.requestBody);
			let i = 0;
			while (i < jsonBody.rosters.length) {
				let roster = shift ? shift.rosters.models[i] : jsonBody.rosters[i];
				//Since only jsonBody.rosters[i] will have the shift_event_overrides array, hence looping instead of roster
				jsonBody.rosters[i].shift_event_overrides.forEach(shiftOverride => {
					let overriddenValue = shiftOverride.action === 'CREATE';
					roster.shift_events[0].overridden = overriddenValue;
					shift ? shift.rosters.models[i] = roster : jsonBody.rosters[i] = roster;
				});
				i++;
			}
			return shift || jsonBody;
		}
	);

	server.put(
		'/api/_/oncall/ws/:id/schedules/:schedule_id/shifts/:id/rosters/override',
		(schema, request) => {
			if (server.internalServerError) {
				return new Response(500, {}, ERRORS.internalServerError);
			}
			const req = JSON.parse(request.requestBody);

			const shift = schema.shifts.find(request.params.id);
			let i = 0;
			while (i < shift.rosters.models.length) {
				shift.rosters.models[i].shift_events[0].event_start_date_time =
					req.rosters[i].shift_event_overrides[0].override_from;
				shift.rosters.models[i].shift_events[0].event_end_date_time =
					req.rosters[i].shift_event_overrides[0].override_to;
				shift.rosters.models[i].shift_events[0].overridden = true;
				i++;
			}
			return {
				shift,
			};
		}
	);

	server.get('/api/_/oncall/shift-events/current', function (schema, request) {
		const scheduleId = request.queryParams?.schedule_id;
		const schedule = schema.schedules.find(scheduleId);
		const shifts = schedule.shifts;

		let shiftEvents = [];
		shifts.models.forEach((shift) => {
			let rosters = this.serialize(shift.rosters).rosters;

			rosters.forEach((roster) => {
				let events = roster.shift_events.map((shiftEvent) => ({
					...shiftEvent,
					shift: this.serialize(shift).shift,
					schedule: this.serialize(schedule).schedule,
					roster_type: roster.roster_type
				}));

				shiftEvents = [...shiftEvents, ...events ];
			});
		});

		return { shift_events: shiftEvents };
	});

	shiftReminderRoutes(server);
}

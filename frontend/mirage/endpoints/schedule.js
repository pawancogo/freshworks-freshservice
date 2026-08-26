import Response from 'ember-cli-mirage/response';
import escalationPolicyRoutes from './oncall-schedule/escalation-policy';
import shiftRoutes from './oncall-schedule/shift';
import incidentNotificationRoutes from './oncall-schedule/incident-notification';

const ERRORS = {
	internalServerError: {
		message: 'Something went wrong',
		errors: [{ detail: { code: 'Internal server error' }, status: '500' }],
	},
	duplicateScheduleError: {
		message: "One or more fields didn't meet the constraints",
		error_type: "validation_failed",
		errors: [{ code: 'ocs_duplicate_schedule', message: "Schedule with the given name already exists" }],
	}
}

export default function (server) {
	
	server.get('/api/_/oncall/ws/:id/schedules', (schema, request) => {
		let { page, page_size, query } = request.queryParams;
		let filterSchedules = schema.schedules.all();
		if (query) {
			filterSchedules = filterSchedules.filter((schedule) => schedule.name.startsWith(query));
		}

		const count = filterSchedules.length;
		const startIndex = (+page - 1) * page_size;

		return {
			schedules: filterSchedules.slice(startIndex, startIndex + page_size).models,
			meta: {
				page_number: request.queryParams.page,
				page_size: request.queryParams.page_size,
				total_items: count,
			}
		};
	});
	
	server.post('/api/_/oncall/ws/:id/schedules', (schema, request) => {
		if (server.internalServerError) {
			return new Response(500, {}, ERRORS.internalServerError);
		}
		if (server.duplicateScheduleError) {
			return new Response(400, {}, ERRORS.duplicateScheduleError);
		}
		let payload = JSON.parse(request.requestBody);
		return schema.create('schedule', payload);
	});

	server.get('/api/_/oncall/ws/:id/schedules/:id');
	
	server.put('/api/_/oncall/ws/:id/schedules/:id', (schema, request) => {
		let payload = JSON.parse(request.requestBody);
		if (schema.schedules.where({ name: payload.name }).length) {
			return new Response(409, {}, ERRORS.duplicateScheduleError);
		}
		if (server.internalServerError) {
			return new Response(500, {}, ERRORS.internalServerError);
		}
		const schedule = schema.schedules.find(request.params.id);
		schedule.update(payload);
		return schedule;
	});

	server.delete('/api/_/oncall/ws/:id/schedules/:id', (schema, request) => {
		if (server.internalServerError) {
			return new Response(500, {}, ERRORS.internalServerError);
		}
		const schedule = schema.schedules.find(request.params.id);
		schedule.destroy();
		return new Response(204, {}, {});
	});

	server.put('/api/_/ocs/users/bulk-update', (schema, request) => {
		if (server.internalServerError) {
			return new Response(500, {}, ERRORS.internalServerError);
		}
		if (server.message) {
			return {
				message: 'Update failed',
			};
		}
		let payload = JSON.parse(request.requestBody);
		payload.users.forEach(user => {
			let userToUpdate = schema.users.findBy({email : user.email});
			//If there is no record found in user schema, find in requester schema
			if(!userToUpdate) {
				userToUpdate = schema.requesters.findBy({email : user.email});
			}
			if(userToUpdate) {
				userToUpdate.update({mobile: userToUpdate.mobile, phone: userToUpdate.phone});
			}
		});
		
		const response = payload.users.map(user => {
			return {
				data: user
			}
		})
		return {
			users: response,
		};
	});

	escalationPolicyRoutes(server);
	shiftRoutes(server);
	incidentNotificationRoutes(server);
}

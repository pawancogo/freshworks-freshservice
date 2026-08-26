import Response from 'ember-cli-mirage/response';

const ERRORS = {
	internalServerError: {
		message: 'Something went wrong',
		errors: [{ detail: { code: 'Internal server error' }, status: '500' }],
	},
};

export default function shiftReminderRoutes(server) {

	server.get('/api/_/oncall/ws/:id/schedules/:schedule_id/shifts/:id/reminder-preferences', (schema, request) => {
		console.log('Mirage: GET reminder-preferences called', request.url);
		if (server.internalServerError) {
			return new Response(500, {}, ERRORS.internalServerError);
		}
		return {
			id: 1,
			channels: [2], // EMAIL
			reminder_time_in_minutes: 30,
			is_admin_overridden: true,
			enabled: false
		};
	});

	server.get('/api/_/oncall/ws/:id/schedules/:schedule_id/shifts/reminder-preferences/default', (schema, request) => {
		console.log('Mirage: GET default reminder-preferences called', request.url);
		if (server.internalServerError) {
			return new Response(500, {}, ERRORS.internalServerError);
		}
		return {
			channels: [2], // EMAIL
			reminder_time_in_minutes: 30,
			is_admin_overridden: false,
			enabled: true
		};
	});

	server.post('/api/_/oncall/ws/:id/schedules/:schedule_id/shifts/:id/reminder-preferences', (schema, request) => {
		if (server.internalServerError) {
			return new Response(500, {}, ERRORS.internalServerError);
		}
		let jsonBody = JSON.parse(request.requestBody);
		return {
			id: 1,
			...jsonBody
		};
	});

	server.put('/api/_/oncall/ws/:id/schedules/:schedule_id/shifts/:id/reminder-preferences', (schema, request) => {
		console.log('Mirage: PUT reminder-preferences called', request.url);
		if (server.internalServerError) {
			return new Response(500, {}, ERRORS.internalServerError);
		}
		let jsonBody = JSON.parse(request.requestBody);
		return {
			...jsonBody
		};
	});

}

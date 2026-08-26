import Response from 'ember-cli-mirage/response';

function subscriberGroupPayload(record) {
	if (!record) {
		return null;
	}
	const serviceIds = record.service_ids ?? [];
	const subscribeAll = record.subscribe_all_services ?? false;
	return {
		id: record.id,
		name: record.name,
		type: record.type,
		status: record.status,
		verified: record.verified,
		verification_required: record.verification_required,
		external_reference: record.external_reference ?? null,
		subscription: {
			service_ids: serviceIds,
			subscribe_all_services: subscribeAll,
		},
	};
}

function payloadFromRequestBody(request) {
	const body = JSON.parse(request.requestBody);
	const sg = body.subscriber_group || {};
	const sub = sg.subscription || {};
	return {
		name: sg.name,
		type: sg.type,
		verification_required: sg.verification_required,
		external_reference: sg.external_reference ?? null,
		service_ids: sub.service_ids ?? sg.service_ids ?? [],
		subscribe_all_services: sub.subscribe_all_services ?? sg.subscribe_all_services ?? false,
	};
}

export default function subscriberGroupRoutes(server) {
	server.post('/api/_/status/pages/:id/subscriber-groups', (schema, request) => {
		if (server.subscriberGroupConflict) {
			return new Response(409, {}, { errors: [{ detail: { field: 'base', code: 'conflict' } }] });
		}
		const attrs = payloadFromRequestBody(request);
		const record = schema.subscriberGroups.create({
			name: attrs.name ?? 'New Group',
			type: attrs.type ?? 2,
			status: 1,
			verified: true,
			verification_required: attrs.verification_required ?? false,
			subscribe_all_services: attrs.subscribe_all_services,
			service_ids: attrs.service_ids,
			external_reference: attrs.external_reference,
		});
		return { subscriber_group: subscriberGroupPayload(record) };
	});

	server.get('/api/_/status/pages/:id/subscriber-groups/:groupId', (schema, request) => {
		const group = schema.db.subscriberGroups?.find(request.params.groupId);
		if (!group) {
			return new Response(404, {}, { errors: [{ detail: 'Not found' }] });
		}
		return { subscriber_group: subscriberGroupPayload(group) };
	});

	server.put('/api/_/status/pages/:id/subscriber-groups/:groupId', (schema, request) => {
		const id = request.params.groupId;
		const group = schema.subscriberGroups.find(id);
		if (!group) {
			return new Response(404, {}, { errors: [{ detail: 'Not found' }] });
		}
		const attrs = payloadFromRequestBody(request);
		group.update({
			name: attrs.name ?? group.name,
			type: attrs.type ?? group.type,
			verification_required: attrs.verification_required ?? group.verification_required,
			subscribe_all_services: attrs.subscribe_all_services ?? group.subscribe_all_services,
			service_ids: attrs.service_ids ?? group.service_ids,
			external_reference: attrs.external_reference ?? group.external_reference,
		});
		return { subscriber_group: subscriberGroupPayload(group) };
	});
}

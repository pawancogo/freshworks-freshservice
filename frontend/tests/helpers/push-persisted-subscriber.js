/**
 * Pushes a persisted subscriber into the store so `model.isNew` is false (edit flows).
 * Uses REST/ActiveModel-style keys expected by the subscriber serializer.
 */
export function pushPersistedSubscriber(store, attrs = {}) {
	const id = attrs.id ?? '1';
	const verified = attrs.verified ?? false;
	const defaultStatus = verified ? 1 : 2;
	store.pushPayload({
		subscribers: [
			{
				id,
				email: attrs.email ?? 'user@example.com',
				type: attrs.type ?? 3,
				verified,
				status: attrs.status ?? defaultStatus,
				verification_required: attrs.verification_required ?? false,
				is_stakeholder: attrs.is_stakeholder ?? false,
				subscribe_all_services: attrs.subscribe_all_services ?? false,
				service_ids: attrs.service_ids ?? [],
				timezone: attrs.timezone ?? 'chennai',
			},
		],
	});
	return store.peekRecord('subscriber', String(id));
}

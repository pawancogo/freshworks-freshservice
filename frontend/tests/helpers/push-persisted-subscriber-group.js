/**
 * Pushes a persisted subscriber-group into the store so `model.isNew` is false (edit flows).
 */
export function pushPersistedSubscriberGroup(store, attrs = {}) {
	const id = attrs.id ?? '1';
	store.push({
		data: {
			id: String(id),
			type: 'subscriber-group',
			attributes: {
				name: attrs.name ?? 'Test Group',
				type: attrs.type ?? 2, // REQUESTER_GROUP
				status: attrs.status ?? 1, // active
				verified: attrs.verified ?? true,
				verificationRequired: attrs.verification_required ?? false,
				subscribeAllServices: attrs.subscribe_all_services ?? false,
				serviceIds: attrs.service_ids ?? [],
				externalReference: attrs.external_reference ?? null,
			},
		},
	});
	return store.peekRecord('subscriber-group', String(id));
}

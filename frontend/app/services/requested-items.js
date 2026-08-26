import Service, { inject as service } from '@ember/service';

/**
 * Deduplicates concurrent `store.query('requested-item', { ticket_id })` and reuses
 * records already in the store via peekRequestedItemsForTicket.
 */
export default class RequestedItemsService extends Service {
	@service store;

	/** Last `requestedItems.meta` from the list API per ticket (for callers that peek hit). */
	_metaByTicketId = new Map();

	_inFlight = new Map();

	/**
	 * Stable Map key: `model.id` is often a number while other code may use string ids; one key prevents duplicate in-flight requests.
	 *
	 * @param {string|number|null|undefined} ticketId
	 * @returns {string|null}
	 */
	_ticketCacheKey(ticketId) {
		if (ticketId == null) return null;
		return String(ticketId);
	}

	/**
	 * @param {string|number|null|undefined} ticketId
	 * @returns {Promise<{ records: import('@ember-data/model').default[], meta: object }>}
	 */
	loadRequestedItems(ticketId, initialLoad = false) {
		if (ticketId == null) {
			return Promise.resolve({ records: [], meta: {} });
		}

		const key = this._ticketCacheKey(ticketId);
		const peeked = this.store.peekAll('requested-item').filter((ri) => {
			return !ri.isDestroying && !ri.isDeleted && String(ri.ticketId) === ticketId;
		});

		if (initialLoad && peeked.length > 0) {
			return Promise.resolve({
				records: peeked,
				meta: this._metaByTicketId.get(key) || {},
			});
		}

		let pending = this._inFlight.get(key);
		if (pending) return pending;

		pending = this.store
			.query('requested-item', { ticket_id: ticketId })
			.then((requestedItems) => {
				const meta = requestedItems.meta || {};
				this._metaByTicketId.set(key, meta);
				return {
					records: requestedItems.toArray(),
					meta,
				};
			})
			.catch((err) => {
				throw err;
			})
			.finally(() => this._inFlight.delete(key));

		this._inFlight.set(key, pending);
		return pending;
	}

	invalidateTicket(ticketId) {
		const key = this._ticketCacheKey(ticketId);
		if (key == null) return;
		this._metaByTicketId.delete(key);
	}
}

import Service, { inject as service } from '@ember/service';
import { loc } from '@ember/string';
import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import { URLS } from 'freshservice/constants/app-constants';

export default class ProfileAvatarService extends Service {
	@service md5;
	@service fetch;

	/* To prevent redundant perf-impacting duplicate avatar url fetch calls for the same user */
	requestCache = new Map();

	async getAvatarUrl(actorId) {
		assert("'actorId' is required to generate avatar url", isPresent(actorId));

		// Return existing promise if present already
		let _requestedPromise = this.requestCache.get(actorId);
		if (_requestedPromise) {
			return await _requestedPromise;
		}

		// Proceed for new fetch
		const key = `actor_id:${actorId}`;
		const encryptedHash = this.md5.encrypt(key);
		const url = loc(URLS.USER_PROFILE_IMG_URL, [actorId, encryptedHash]); // `users/x/profile_image_no_blank?hashval=y`

		let _requestingPromise = this.fetch.request(url, { method: 'GET' });
		this.requestCache.set(actorId, _requestingPromise);

		// Success/failure handling to be taken care by the invoking component
		return await _requestingPromise;
	}
}

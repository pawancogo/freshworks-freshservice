import Service from '@ember/service';
import { inject as service } from '@ember/service';
import { LOCALE_MAPPING } from 'freshservice/constants/locales';

/**
 * @name RequestHeaderService
 * @public
 * @description
 * - Can be used to add any custom request headers or default header overrides
 * - Currently used to override the default header `Accept-Language`
 */
export default class RequestHeaderService extends Service {
	@service currentUser;
	@service currentAccount;

	/**
	 * `Accept-Language`: Requests backend to respond with actual translated strings, instead of translation keys.
	 */
	get headers() {
		const locale = this.currentUser.language || this.currentAccount.language || 'en';

		return {
			'Accept-Language': LOCALE_MAPPING[locale]
		};
	}
}

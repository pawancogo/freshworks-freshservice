import AuthResponseHandlerAdapter from './auth-response-handler';
import ENV from 'freshservice/config/environment';

export default class MicroserviceAdapter extends AuthResponseHandlerAdapter {

	get envModuleConfig() {
		return ENV?.APP?.microservices[this.microserviceModule?.name] || { url: '', headers: {}};
	}

	get headers() {
		const apiHeaders = super.headers || {};
		return ENV.environment === 'development' ? {
			...apiHeaders,
			...this.envModuleConfig?.headers
		} : apiHeaders
	}

	get host() {
		if (ENV.environment === 'development' && this.envModuleConfig?.url) {
			const HOST_URL = this.envModuleConfig.url;
			return `${HOST_URL}/api/_`;
		}
		return super.host;
	}
}

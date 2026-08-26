import Service from '@ember/service';
import ENV from "freshservice/config/environment";

export default class V1ApiService extends Service {
	
	get domain() {
		return (ENV.environment === 'development') ? `http://${window.location.hostname}:4000` : `${window.location.protocol}//${window.location.hostname}`;
	}
} 

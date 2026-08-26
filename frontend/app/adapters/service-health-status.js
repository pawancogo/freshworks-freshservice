import PathForProxyAdapter from 'freshservice/Class/PathForProxyAdapter';
import { AMS_NAMESPACE } from 'freshservice/constants/ams/common';

export default class ServiceHealthStatusAdapter extends PathForProxyAdapter {
	get host() {
		return `${super.host}/${AMS_NAMESPACE}`;
	}
}

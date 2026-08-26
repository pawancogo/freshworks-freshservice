import ApplicationAdapter from './application';
import { computed } from '@ember/object';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';

export default class DocumentTemplateAdapter extends ApplicationAdapter {

	@computed
	get host() {
		const wsPrefix = workspaceUrlPrefix();
		return `${super.host}/${wsPrefix}admin`;
	}
}

import TCPRFilterSerializer from 'freshservice/Class/serializers/tcpr-filter';
import { getOwner } from '@ember/application';
import { pluralize } from 'ember-inflector';

export default class WorkspaceFilterSerializer extends TCPRFilterSerializer {
	module = 'workspace';
	modulePlural = pluralize(this.module);
	moduleService = getOwner(this).lookup(`service:${this.modulePlural}`);
}

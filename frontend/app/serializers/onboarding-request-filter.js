import TCPRFilterSerializer from 'freshservice/Class/serializers/tcpr-filter';
import { getOwner } from '@ember/application';
import { MODULE_CONFIG } from 'freshservice/constants/employees/onboarding/module-config';
import { pluralize } from 'ember-inflector';

export default class OnboardingRequestFilterSerializer extends TCPRFilterSerializer {
	module = MODULE_CONFIG.module;
	modulePlural = pluralize(this.module);
	moduleService = getOwner(this).lookup(`service:${this.modulePlural}`);
}

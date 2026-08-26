import TCPRFilterSerializer from 'freshservice/Class/serializers/tcpr-filter';
import { getOwner } from '@ember/application';
import { MODULE_CONFIG } from 'freshservice/constants/releases/module-config';
import { pluralize } from 'ember-inflector';
import { moduleListPageFeatures } from 'freshservice/utils/module-view';
import { inject as service } from '@ember/service';

export default class ReleaseFilterSerializer extends TCPRFilterSerializer {
	@service currentAccount;
	
	module = MODULE_CONFIG.module;
	modulePlural = pluralize(this.module);
	moduleService = getOwner(this).lookup(`service:${this.modulePlural}`);
	moduleListPageFeatures = moduleListPageFeatures(this.module, this.currentAccount);
	hasAdvancedFiltersFeature = this.moduleListPageFeatures.hasSearchPlatformSupport && this.moduleListPageFeatures.hasAdvancedFiltersFeature;
}

import ApplicationSerializer from 'freshservice/serializers/application';
import TCPRFilterSerializer from 'freshservice/Class/serializers/tcpr-filter';
import { getOwner } from '@ember/application';
import { MODULE_CONFIG } from 'freshservice/constants/journeys/requests/module-config';
import { pluralize } from 'ember-inflector';
import { getViewPayload, moduleListPageFeatures } from 'freshservice/utils/module-view';

// TODO: Write a parent FilterSerializer to TCPRFilterSerializer and extend it here
export default class JourneyRequestFilterSerializer extends TCPRFilterSerializer {
	module = MODULE_CONFIG.module;
	modulePlural = pluralize(this.module);
	moduleService = getOwner(this).lookup(`service:${this.modulePlural}`);
	moduleListPageFeatures = moduleListPageFeatures(this.module, this.currentAccount);
	hasAdvancedFiltersFeature = this.moduleListPageFeatures.hasSearchPlatformSupport && this.moduleListPageFeatures.hasAdvancedFiltersFeature;

	_handleRecord(payload) {
		if (this.hasAdvancedFiltersFeature) {
			return;
		}
		super._handleRecord(payload);
	}

	serialize(snapshot, options) {
		if (this.hasAdvancedFiltersFeature) {
			const json = ApplicationSerializer.prototype.serialize.call(this, snapshot, options);
			const record = snapshot.record;
			const modelParams = snapshot?.adapterOptions?.modelParams;

			let queryHash = null;
			let advancedQueryHash = null;

			if (
				modelParams.advanced_query_hash ||
				(!modelParams.query_hash && record.advancedQueryHash)
			) {
				advancedQueryHash = record.advancedQueryHash;
			} else {
				queryHash = record.queryHash;
			}

			return getViewPayload(json, record, modelParams, queryHash, this.hasAdvancedFiltersFeature, advancedQueryHash);
		}
		return super.serialize(snapshot, options);
	}
}

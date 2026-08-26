import TCPRFilterSerializer from 'freshservice/Class/serializers/tcpr-filter';
import { getOwner } from '@ember/application';
import { MODULE_CONFIG } from 'freshservice/constants/alerts/module-config';
import { pluralize } from 'ember-inflector';

export default class AlertFilterSerializer extends TCPRFilterSerializer {
	module = MODULE_CONFIG.module;
	modulePlural = pluralize(this.module);
	moduleService = getOwner(this).lookup(`service:${this.modulePlural}`);

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		if ('query_hash' in json && Array.isArray(json.query_hash)) {
			json.query_hash.forEach((query) => {
				const { condition, value } = query;
				const isDateCondition = ['occurrence_time', 'updated_at'].includes(
					condition
				);

				if (isDateCondition && value?.from && value?.to) {
					const formatDate = (val) =>
					this.moment.moment(val).locale('en').format();
					query.value.from = formatDate(value.from);
					query.value.to = formatDate(value.to);
				}
			});
		}
		return json;
	}
}

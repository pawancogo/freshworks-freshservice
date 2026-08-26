import { belongsTo } from '@ember-data/model';
import { fragment } from 'ember-data-model-fragments/attributes';
import { inject as service } from '@ember/service';

import EmbedModel from './embed';

export default class StatusPageBadgeModel extends EmbedModel {
	@service currentAccount;

	@belongsTo('status-attachment') logo;

	@fragment('status-page/fragments/badge-settings', {
		defaultValue() {
			return {};
		}
	}) settings;

	embedCode(statusPageUrl) {
		let badgeUrl = 'https://assets.freshservice.com/status/embeds/badges.js';
		if(window.APP_ENV === 'development' ||  window.APP_ENV === 'staging') {
			badgeUrl = badgeUrl.replace('freshservice', 'freshgenie');
		}
		const code =
`<fs-status-badge badge-id="${this.id}" domain="${statusPageUrl.replace('https://', '')}"></fs-status-badge>
<script type="module" src="${badgeUrl}"></script>`;
		return code;
	}
}

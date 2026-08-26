import { fragment } from 'ember-data-model-fragments/attributes';
import { inject as service } from '@ember/service';

import EmbedModel from './embed';

export default class StatusPageWidgetModel extends EmbedModel {
	@service currentAccount;

	@fragment('status-page/fragments/widget-settings', {
		defaultValue() {
			return {};
		}
	}) settings;

	embedCode(statusPageUrl) {
		let widgetUrl = 'https://assets.freshservice.com/status/embeds/widgets.js';
		if(window.APP_ENV === 'development' ||  window.APP_ENV === 'staging') {
			widgetUrl = widgetUrl.replace('freshservice', 'freshgenie');
		}
		const code =
		`<script>
	const fsWidgetConfig = {
		domain: "${statusPageUrl.replace('https://', '')}",
		id: "${this.id}",
	};
</script>
<script type="module" src="${widgetUrl}"></script>`;
		return code;
	}
}

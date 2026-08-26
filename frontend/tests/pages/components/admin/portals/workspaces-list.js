import { collection, create } from 'ember-cli-page-object';

export default create({
	list: {
		scope: '.ws-modal-list',
		items: collection('.ws-row', {
			name: {
				scope: '.ws-name'
			}
		})
	}
});

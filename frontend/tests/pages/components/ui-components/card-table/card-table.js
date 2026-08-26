import { create, isVisible, collection, attribute} from 'ember-cli-page-object';

export default create({
	cardTable: isVisible('[data-test-id="card-table"]'),
	rows: collection('[data-test-id="card-table-body"] [data-test-id="card-table-row"]', {
		cells: collection('[data-test-id="card-table-cell"]', {
			style: attribute('style')
		})
	})
});

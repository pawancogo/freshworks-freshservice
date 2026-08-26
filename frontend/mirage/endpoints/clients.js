import { A } from '@ember/array';
import PORTAL_API_RESPONSE from 'freshservice/mirage/fixtures/autocomplete-msp-portals';
import CLIENT_FORM_FIELDS from 'freshservice/mirage/fixtures/clients/client-form-fields';
import clientFilters from 'freshservice/mirage/fixtures/client-filters';
import clientTableHeaders from 'freshservice/mirage/fixtures/workspaces/client-table-headers';

export default function clientsRoutes(server) {
	server.get('/api/_/clients/:id', (schema, request) => {
		const { id } = request.params;
		const client = A(schema.db.clients).find(id);
		return { client };
	});

	server.get('/api/_/workspace_form_fields', () => {
		return CLIENT_FORM_FIELDS;
	});

	server.get('/api/_/workspaces-import/import-status', () => {
		return {
			"success": true,
			"import_running": false,
			"import_status": {
				"total": 0,
				"created": 0,
				"updated": 0,
				"failed": 0,
				"user": "samrudh.shetty@freshworks.com",
				"started_at": "2025-01-24 17:24:09 +0530"
			}
		}
	})

	server.get('/api/_/locations-import/import-status', () => {
		return {
			"success": true,
			"import_running": false,
			"import_status": {
				"total": 0,
				"created": 0,
				"updated": 0,
				"failed": 0,
				"user": "samrudh.shetty@freshworks.com",
				"started_at": "2025-01-24 17:24:09 +0530"
			}
		}
	})

	server.post('/api/_/workspaces-import/map-fields', () => {
		return {
			"success": true,
			"csv_fields": [
			  {
				"name": "Text_field_one",
				"id": 0,
				"value": "record 2"
			  },
			  {
				"name": "field two",
				"id": 1,
				"value": "value 1"
			  }
			],
			"workspace_fields": [
			  {
				"name": "text_field_one",
				"label": "text_field_one",
				"required": true
			  },
			  {
				"name": "number_field_one",
				"label": "number field one",
				"required": false
			  }
			]
		  }
	})
	server.get('/api/_/portals', (schema, request) => {
		const { query } = request.queryParams;
		if (query === 'test') {
			return PORTAL_API_RESPONSE;
		}
		return {};
	});
	
	server.get('/api/_/workspace_views/headers', () => {
		return { headers: clientTableHeaders };
	});

	server.post('api/_/workspace_views/headers', (schema, request) => {
		let { columns, frozen_columns } = JSON.parse(request.requestBody);

		if (!frozen_columns.length) {
			frozen_columns = [];
		}

		const response = [];

		clientTableHeaders.forEach((header) => {
			let temp = { ...header };
			if (columns[header.name]) {
				temp.position = columns[header.name];
			}
			temp.selected = columns[header.name] ? true : false;
			temp.frozen = frozen_columns.includes(header.name);
			temp.fixed = frozen_columns.includes(header.name);

			response.push(temp);
		});

		return { headers: response };
	});

	server.get('/api/_/workspace_filters', () => {
		let models = clientFilters;
		return {
			workspace_filters: clientFilters,
			meta: { editable_filter_ids: models.map((m) => m.id) },
		};
	});

	server.get('/api/_/workspace_filters/:id', (schema, request) => {
		const filterId = request.params.id;

		return { workspace_filter: clientFilters.find((filter) => filter.id === filterId) };
	});
}

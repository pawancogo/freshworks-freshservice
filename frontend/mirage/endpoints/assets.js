const RELATIONSHIP_JOB_ID = 'b5c94fd5-56a2-4ec2-8942-8a67cab380cc';

import SERVICE_TYPES from 'freshservice/mirage/fixtures/asset-type-services';
import fulfill_request_list  from '../fixtures/fulfil-request-list';
import cloud_asset_request_list from '../fixtures/cloud-asset-request-list';
import ASSET_TYPE_FIELDS from "freshservice/mirage/fixtures/asset-type-fields";
import { getModifiedAssetTypeFields } from 'freshservice/mirage/helpers/services-asset-fields';


const assetsList = (schema, request, module) => {
	let assetList;
	const itemsPerPage = 30;
	const currentPage = request.queryParams?.page;
	const searchTerm = request.queryParams?.search_term;
	const ciTypeID = request.queryParams?.ci_type_id;
	if(['fulfill_filter', 'ticket_filter'].includes(request.queryParams?.filter_type)) {
		assetList = fulfill_request_list;
		if (request.queryParams.search_term) {
			assetList = assetList.filter(asset =>
				asset.name.includes(request.queryParams.search_term)
			)
		}
		return {
			[module]: assetList,
			"meta": {
				"total_items": 2,
				"total_pages": 1,
				"current_page": 1
			}
		}
	}
	assetList = schema.db.assets.filter(asset => (
		(ciTypeID ? asset.ciTypeID === parseInt(ciTypeID) : true) &&
		(searchTerm ? asset.name.toLowerCase().indexOf(searchTerm.toLowerCase()) > -1 : true)
	));
	return {
		[module]: assetList.slice( (currentPage - 1) * itemsPerPage, currentPage * itemsPerPage),
		meta: {
			total_items: assetList.length,
			total_pages: parseInt(assetList.length / itemsPerPage + ( assetList.length % itemsPerPage > 0 ? 1 : 0)),
			current_page: request.queryParams?.page
		}
	}
}

export default function assetRoutes(server) {
	server.loadFixtures('asset-states');
	// Relationship map list api
	server.get('/api/_/assets/:id/relationships', (schema) => {
		return {
			relationships: schema.db.relationshipMaps[0],
			meta: schema.db.relationshipMaps[0].meta
		};
	});

	// Add relationship api
	server.post('/api/_/assets/:id/relationships', () => {
		return {
			job_id: RELATIONSHIP_JOB_ID
		};
	});

	// Add relationship background job status
	server.get(`/api/_/jobs/${RELATIONSHIP_JOB_ID}`, () => {
		return {
				'relationships': [{
					'success': true
				}],
				'status': 'success'
			}
	});

	// Asset type list api
	server.get('/api/_/asset_types', (schema) => {
		let assetTypes = schema.db.assetTypes;

		return {
			asset_types: assetTypes,
			meta: {
				count: assetTypes.length
			}
		};
	});

	server.put('/api/_/asset_types/:id', (schema, request) => {
		const { id } = request.params;
		schema.assetTypes.find(`${id}`).update(JSON.parse(request.requestBody));
		return new Response(204, {}, {});
	});

	server.get("/api/_/asset_types/subtypes", (schema, request) => {
		// TODO: Constants to be removed and replaced with fixtures in the test suite.
		if (request.queryParams.ref_id === '105000000000000') {
			return { asset_types: SERVICE_TYPES };
		} else if (request.queryParams.ref_id === '110000000000000') {
			return {asset_types: schema.db.assetTypes};
		}
	});

	server.get("/api/_/assets/:display_id/contracts", () => {
		return [];
	});

	server.get('/api/_/asset_types/:id/fields', function (schema, request) {
		if (server.avoidUsingFixturesInAssetTypeFields) {
			return getModifiedAssetTypeFields.call(this, schema, server.assetTypeOptions?.additionalFields || false);
		}
		// TODO: Remove the below code which is using fixtures
		const assetTypeId = request.params['id'];
		let typeFields = ASSET_TYPE_FIELDS;
		if(assetTypeId === '11') {
			//Getting first 3 type fields General, Assignment and Services
			typeFields = ASSET_TYPE_FIELDS.slice(0,3);
		}
		return {
			asset_type_fields: typeFields
		};
	});

	// Relationship type list api
	server.get('/api/_/relationship_types', (schema) => {
		let relationshipTypes = schema.db.relationshipTypes;

		return {
			relationship_types: relationshipTypes,
			meta: {
				count: relationshipTypes.length
			}
		};
	});

	// Node list api
	server.get('/api/_/nodes/:module/:node_id', (schema) => {
		let relationshipMapNodes = schema.db.relationshipMapNodes;

		return {
			nodes: relationshipMapNodes,
			meta: {
				count: relationshipMapNodes.length
			}
		};
	});

	// Node search api
	server.get('/api/_/assets/search', (schema, request) => {
		let relationshipMapNodes = schema.db.relationshipMapNodes,
			searchTerm = request.queryParams.q,
			filteredNodes = relationshipMapNodes.filter(node => node.name.includes(searchTerm));

		return {
			results: filteredNodes,
			meta: {
				count: filteredNodes.length
			}
		};
	});

	// Department Node Get Details api
	server.get('/api/_/relationships/departments/:node_id', (schema) => {
		return schema.db.relationshipDeptDetails[0];
	});

	// Asset Node Get Details api
	server.get('/api/_/relationships/assets/:node_id', (schema) => {
		return schema.db.relationshipAssetDetails[0];
	});

	// Requesters Node Get Details api
	server.get('/api/_/relationships/requesters/:node_id', (schema) => {
		return  schema.db.relationshipReqDetails[0];

	});

	// Issue count api
	server.get('/api/_/assets/:node_id/issues', () => {
		return {
			issues: {
				changes_count: 30,
				problems_count: 30,
				releases_count: 30,
				tickets_count: 30
			}
		};
	});

	// Issues api
	server.get('/api/_/assets/:node_id/requests', (schema, request) => {
		let relationshipMapIssues = schema.db.relationshipMapIssues,
			key = request.queryParams.request_type;

		return {
			[key]: relationshipMapIssues,
			meta: {
				count: 30
			}
		};
	});

	server.get('/api/_/assets/states', (schema) => {
		return { states: schema.db.assetStates };
	});

	server.get('/api/_/assets', (schema, request) => assetsList(schema, request, 'assets'));

	server.get('/api/_/cloud-assets', (schema, request) => assetsList(schema, request, 'cloud_assets'));

	server.get('/api/_/assets-to-associate', (schema, request) => {
		const itemsPerPage = request.queryParams?.per_page,
			currentPage = request.queryParams?.page,
			searchTerm = request.queryParams?.search_term,
			ciTypeID = request.queryParams?.asset_type_id,
			ciType = request.queryParams?.asset_type,
			assetList = schema.db.assets.filter(asset => (
				(ciTypeID ? asset.ciTypeID === parseInt(ciTypeID) : true) &&
				(searchTerm ? asset.name.toLowerCase().indexOf(searchTerm.toLowerCase()) > -1 : true)
			));

			if(ciType === 'service') {
				assetList.push(...schema.db.services);
			}
		return {
			assets: assetList.slice( (currentPage - 1) * itemsPerPage, currentPage * itemsPerPage),
			meta: {
				labels: [{
					position: 1,
					label: 'Name',
					name: 'name'
				}, {
					position: 2,
					label: 'Location',
					name: 'location',
					nested_fields: [{
						label: 'CI Type',
						name: 'ciTypeID'
					}]
				}],
				total_count: assetList.length
			}
		}
	});

	server.get('/api/_/asset-type-fields', (schema, request) => {
		const fieldType = request.queryParams?.field_type,
			response = {
				meta: {}
			};

		if ( fieldType === 'default_fields' ) {
			response.default_fields = schema.db.assetTypeFields.filter(assetTypeField => assetTypeField.default);
		} else {
			response.type_fields = schema.db.assetTypeFields.filter(assetTypeField => !assetTypeField.default);
			response.meta.type_fields_count = response.type_fields.length;
		}
		return response;
	});
	server.get('/api/_/channel/phone/settings/play_recording', () => {
		let response = {
			recording: {
			  url: "https://freetestdata.com/wp-content/uploads/2021/09/Free_Test_Data_100KB_MP3.mp3"
			}
		  }
		
		return response;
	});
	server.delete('/api/_/cloud-assets/bulk-destroy', (schema, request) => {
		const id = request.queryParams?.ids;
		let job_id = 'success'
		if(id == '0,1'){
			job_id = 'partial'
		}
		else if(id == '0,1,2'){
			job_id = 'failed'
		}
		return {
			job_id
		}
	});

	server.put('/api/_/cloud-assets/bulk-restore', (schema, request) => {
		const id = request.queryParams?.ids;
		let job_id = 'restore-success'
		if(id == '0,1,2'){
			job_id = 'restore-partial'
		}
		return cloud_asset_request_list[job_id]
	});

	server.delete('/api/_/cloud-assets/bulk-delete-forever', () => {}, 204);

	server.delete('/api/_/cloud-assets/empty-trash', () => {}, 204);

	server.get('/api/_/cloud-assets/catalog-item', () => {
		const actionTypes = ['start', 'stop', 'restart'];
		return {
			catalog_items: actionTypes.map(action_name => (
				{
					catalog_display_id: action_name !== 'restart' ? 59 : 0,
					display_id: action_name !== 'restart' ? 59 : 0,
					action_name
				}
			))
		};
	});

	server.get('/api/_/jobs/:id', (schema, request) => {
		const job_id = request.params?.id
		return cloud_asset_request_list[job_id];
	})

	server.get('/api/_/cmdb/device42/proxy/download', function() {
		return {
			qcow2: 'qcow2_url'
		};
	});

	server.get('/api/_/admin/discovery-hub/meta-data', function() {
		return {
			used_basic_discovery: true
		}
	})
}

import Response from "ember-cli-mirage/response";

import loanerItemSlots from "freshservice/mirage/fixtures/loaner-item-slots";
import Agents from "freshservice/mirage/fixtures/agents";
import Users from "freshservice/mirage/fixtures/users";
import Departments from "freshservice/mirage/fixtures/departments";
import Requesters from "freshservice/mirage/fixtures/requesters";

const ERROR = {
	description: "404 Not found",
	errors: [{ message: "Record Not found", status: "404" }],
}

const SAMPLE_CHILD = {
	"careated_at": "2022-05-01T12:05:57+05:30",
	"updated_at": "2022-05-02T20:00:09+05:30",
	"name": "Child Item ",
	"delivery_time": 4,
	"cost": "666.00",
	"category_id": 10,
	"quantity": null,
	"deleted": false,
	"icon_name": "service-catalog-services-default",
	"group_visibility": 1,
	"agent_group_visibility": 1,
	"item_type": 1,
	"ci_type_id": null,
	"visibility": 2,
	"cost_visibility": true,
	"icon_detail": {
		"name": "services-default.png",
		"type": "image/png",
		"url": "http://localhost.freshservice-dev.com:3000/assets/cdn-ignored/sprites/service-catalog/services-default.png"
	},
	"description": "<p>Child Item for parent item</p>\n",
	"mandatory": false,
	"allow_quantity": true,
	"custom_fields": []
};

const SAMPLE_CHILD_CATEGORY = {
	"data": [
		{
			"id": "child-1",
			"name": "Child Category",
			"description": "",
			"hierarchy_info": {
				"show_more": true
			}
		}
	],
	"meta": {
		"show_more": true,
		"next_page": 2
	}
}
	

function generateChildItem(limit, idIndex, term = '') {
	let childSample = {...SAMPLE_CHILD};
	let childItems = [], item, currId;

	for(let i=1; i<(limit + 1); i++) {
		item = {...childSample};
		currId = i + idIndex;
		item.name += term + currId;
		item.id = currId;
		item.display_id = currId;
		childItems.push(item);
	}

	return childItems;
}

export default function serviceRequestRoutes(server) {

	server.get("/api/_/catalog/service-categories", (schema) => {
		return { service_categories:  schema.serviceCategories.all().models };
	})

	server.get("/api/_/catalog/service-items", (schema, request) => {

		if(request.queryParams.category_id && !schema.serviceItems.where({ category_id: request.queryParams.category_id}).models.length) {
			return new Response(404, {}, ERROR)
		}

		const params = request.queryParams;
		const limit = params.per_page || 30;
		const minIndex = ((+params.page - 1) * limit) || 0;
		const maxIndex = (+params.page * limit) || 60;

		let service_items;
		if(request.queryParams.category_id) {
			service_items = schema.serviceItems.where({ category_id: request.queryParams.category_id}).models;
		}
		else {
			service_items = schema.serviceItems.all().models;
		}

		if(request.queryParams.search_term) {
			let term = request.queryParams.search_term.toLowerCase();
			service_items = service_items.filter((item) => item.name.toLowerCase().indexOf(term)>=0)
		}

		if(request.queryParams.filter) {
			service_items = _filterSI(service_items, request.queryParams.filter)
		}
			
		let total_count =  service_items.length;
		service_items = service_items.slice(minIndex, maxIndex); //Pagination

		const meta = {
			total_items: total_count,
			current_page: +params.page,
			per_page: limit,
			total_pages: parseInt(total_count / limit) + ((total_count % limit) > 0 ? 1 : 0)
		};

		return { service_items, meta };
	})

	server.get("/api/_/catalog/service-categories/:id/children", () => {
		return SAMPLE_CHILD_CATEGORY;
	})

	function _filterSI(serviceItems, filterType) {
		switch(filterType) {
			case 'permanent_non_bundle': //filters out loaner & bundle items -> add item request
				return serviceItems.filter((item) => !((item.item_type == 2) || item.is_bundle));
			case 'non_create_child':
				return serviceItems.filter((item) => !(item.is_bundle && item.create_child));
			case 'frequently_requested': //most popular
				return serviceItems.slice(0,3);
		}
	}

	server.get("/api/_/catalog/service-items/:id", (schema, request) => {
		const item = schema.serviceItems.find(request.params.id);

		if(item) {
			return { service_item: item };
		}
		else {
			return new Response(404);
		}
	});

	server.get("/api/_/catalog/service-items/:id/additional-items", (schema, request) => {

		let parentItem = schema.serviceItems.find(request.params.id);

		if(!parentItem.is_bundle) {
			return { service_items: [], meta: {} };
		}

		// Paginate the additional items from all the child items
		const params = request.queryParams;
		const limit = params.per_page || 30;
		const minIndex = ((+params.page - 1) * limit) || 0;
		const maxIndex = (+params.page * limit) || 60;

		let childItems;

		// For Additional Item search parent item
		if(params.search_term) {
			if(params.search_term === 'short') {
				childItems = generateChildItem(5, 190, params.search_term);
			}

			else if(params.search_term === 'long') {
				childItems = generateChildItem(40, 190, params.search_term);
			}
		}
		// For Additional Item search parent item
		else if(request.params.id === '152') {
			childItems = generateChildItem(60, 220);
		}
		else if(request.params.id === '117') {
			childItems = schema.serviceItems.all().models.filter(item => item.id == '153');
		}
		else if(request.params.id === '345') {//location lookup item
			childItems = schema.serviceItems.all().models.filter(item => item.id == '147');
		}
		else if(request.params.id === '73') {//BR Bundle Kit item
			childItems = schema.serviceItems.all().models.filter(item => ['30','74','4','32'].includes(item.id));//4 Adobe packages
		}
		else if(request.params.id === '234') {//Shared nested field collision test item (display_id: 142)
			childItems = schema.serviceItems.all().models.filter(item => item.id == '233');
		} else if(request.params.id === '4204') {//Additional Item new custom field validation test item
			childItems = schema.serviceItems.all().models.filter(item => item.id == '4205');
		}
		else {
			childItems = schema.serviceItems.all().models.filter(item => ![parentItem.id, '152', '153'].includes(item.id));
		}

		let total_count = childItems.length;

		childItems = childItems.slice(minIndex, maxIndex);

		const meta = {
			total_items: total_count,
			current_page: +params.page,
			per_page: limit,
			total_pages: parseInt(total_count / limit) + ((total_count % limit) > 0 ? 1 : 0)
		};

		return { service_items: childItems , meta };
	});

	server.post("/api/_/catalog/service-items/:id/place-request", (schema, request) => {
		if (request.params.id === '152') {
			let requestJSON = JSON.parse(request.requestBody);
			if(!requestJSON.child_items) {
				return new Response(422, {}, {
					"description" : "Validation failed",
					"errors" : [{
						"field"   : "child_items",
						"message" : "Mandatory Additional Item should be included",
						"code"    : "invalid_value"
					}]
				});
			}
		}

		if(server.requestedForDomainMappedToAnotherClient) {
			return new Response(422, {}, {
				"description" : "Validation failed",
				"errors" : [{
					"field"   : "requested_for",
					"message" : "This email domain is already mapped to another client. Check the email address and try again",
					"code"    : "domain_mapped_to_another_client"
				}]
			});
		}

		// Create ticket and requested items
		let response = {
			service_request: {}
		};
		response.service_request.id = 30,
		response.service_request.custom_fields = JSON.parse(request.requestBody).custom_fields;

		return response;

	});

	server.get("/api/_/catalog/service-items/:id/availability", () => {
		return loanerItemSlots[0];
	});

	server.get("/lookup_choices", (schema, request) => {
		let results = [], params = request.queryParams;

		const filterSchema = {
			agents : {
				data: Agents,
				searchKey: 'email',
				setValue: (filtered) => {
					filtered.value = `${filtered.value} <${filtered.email}>`;
				}
			},
			user : {
				data: Users,
				searchKey: 'primary_email',
				setValue: (filtered) => {
					filtered.value = `${filtered.value} <${filtered.primary_email}>`;
				}
			},
			req : {
				data: Requesters,
				searchKey: 'email',
				setValue: (filtered) => {
					filtered.value = `${filtered.name} <${filtered.email}>`;
				}
			},
			dep : {
				data: Departments[0].departments,
				searchKey: 'name',
				setValue: (filtered) => {
					filtered.value = filtered.name;
				}
			}
		}

		// eslint-disable-next-line
		for(let key in filterSchema) {
			if(params.field_name.toLowerCase().includes(key)) {
				let config = filterSchema[key];
				results = config.data.filter((record) => record[config.searchKey]?.toLowerCase().includes(params.q));
				results.forEach(config.setValue);
				break;
			}
		}

		return results;
	});
}

import faker from 'faker';
import { A } from '@ember/array';

import Response from 'ember-cli-mirage/response';

import { TICKET_STATUSES } from 'freshservice/constants/ticket';
import { REQUESTED_ITEM_STAGE_VALUE_BY_KEY } from 'freshservice/constants/service-requests/common';

import { defaultTicketFilters, hiddenTktFilters, hiddenTktFiltersData } from 'freshservice/mirage/constants/module-tickets/list';

import statusIncidentRoutes from 'freshservice/mirage/endpoints/status-page/incident';

import groups from 'freshservice/mirage/fixtures/groups';
import agents from 'freshservice/mirage/fixtures/agents';
import approvals from 'freshservice/mirage/fixtures/ticket_approvals';
import replyTemplates from 'freshservice/mirage/fixtures/reply-template';
import requesters from 'freshservice/mirage/fixtures/autocomplete-requesters';
import departments from 'freshservice/mirage/fixtures/user-departments';
import childTickets from 'freshservice/mirage/fixtures/related-tickets/child_tickets';
import similarIncidents from 'freshservice/mirage/fixtures/related-tickets/similar_incidents';
import initiatingChanges from 'freshservice/mirage/constants/freddy-suggestions/changes';
import similarIncidentsInfo from 'freshservice/mirage/fixtures/related-tickets/similar_incidents_info';
import requester from 'freshservice/mirage/fixtures/requesters';
import associatedProblem from 'freshservice/mirage/fixtures/problems';
import associatedChange from 'freshservice/mirage/fixtures/changes';
import purchaseOrders from 'freshservice/mirage/fixtures/purchase-orders';
import eobTickets from 'freshservice/mirage/fixtures/related-tickets/eob-tickets';
import parentTicket from 'freshservice/mirage/fixtures/related-tickets/parent-ticket';
import freddyTickets from 'freshservice/mirage/fixtures/freddy-suggestions-ticket';
import suggestionFeedback from 'freshservice/mirage/fixtures/suggestion-feedback';
import impactedServices from 'freshservice/mirage/fixtures/associated_impacted_services';
import ticketTableHeaders from 'freshservice/mirage/fixtures/ticket-table-headers';
import msTeamsCollaboration from 'freshservice/mirage/fixtures/ms-teams-collaboration';
import articles from 'freshservice/mirage/fixtures/articles';
import ticketAssociationFields from 'freshservice/mirage/fixtures/ticket-association-fields';
import requesterFormFields from 'freshservice/mirage/fixtures/requester-form-fields';
import requestedItemsList from 'freshservice/mirage/fixtures/requested-items';

const DEFAULT_PER_PAGE = 30;

const MOCK_TICKET_STATS = {
	agent_responded_at: "2022-12-09T11:04:52+05:30",
	assigned_at: null,
	closed_at: null,
	created_at: "2022-12-09T10:32:29+05:30",
	first_assigned_at: null,
	first_resp_time_in_secs: 1943,
	first_responded_at: "2022-12-09T11:04:52+05:30",
	group_escalated: false,
	inbound_count: 2,
	opened_at: null,
	outbound_count: 1,
	pending_since: null,
	requester_responded_at: "2022-12-09T11:04:57+05:30",
	resolution_time_in_secs: 1954,
	resolved_at: null,
	status_updated_at: "2022-12-09T10:32:29+05:30",
	ticket_id: 1018584655,
	updated_at: "2022-12-09T11:05:03+05:30"
};

const ERRORS = {
    'server_error': {
        description: "Error",
	    errors: [{ message: "error", code: 'error', status: "500" }]
	}
}

export default function ticketRoutes(server) {
	server.get('/api/_/tickets/:id/latest_note', (schema, request) => {
	const ticket = A(schema.db.tickets).find(request.params.id);

	if(ticket.conversation) {
		return { conversation: ticket.conversation };
	}

		return { ticket: { description_text: ticket.description_text, id: ticket.id } };
	});

	server.get('/api/_/ticket_statuses', (/*schema, request*/) => {
		return TICKET_STATUSES;
	});

	server.get('/api/_/tickets/fetch_drop_down_values', () => {
		return [
			{ "id": 1, "name": "Open" },
			{ "id": 2, "name": "Change Requested" },
			{ "id": 3, "name": "Closed" }
		];
	});

	// Used in alert details page for association tab
	server.get('/api/_/tickets/:id', (schema, request) => {
		const { id } = request.params;
		const ticket = A(schema.db.tickets).find(id);
		return { ticket };
	});

	server.delete('/api/_/tickets/:id', (schema, request) => {
		let ticket = schema.tickets.find(request.params.id);
		ticket.destroy();
		return new Response(204, {}, {});
	});

	server.delete('/api/_/tickets/delete_multiple', (schema, request) => {
		let ids = request.queryParams.ids.split(',').map(id => +id);
		ids.forEach(id => {
			let ticket = schema.tickets.find(id);
			ticket.destroy();
		});
		return new Response(204, {}, {});
	});

	server.put('/api/_/tickets/assign_multiple', (schema, request) => {
		let { ids, group_id, responder_id } = JSON.parse(request.requestBody);
		ids.forEach(id => {
			let ticket = schema.tickets.find(id);
			ticket.update({ group_id, responder_id });
		});
		return new Response(204, {}, {});
	});

	server.put('/api/_/tickets/pick_up', (schema, request) => {
		let { ids } = JSON.parse(request.requestBody);
		ids.forEach(id => {
			let ticket = schema.tickets.find(id);
			// set to current user id
			ticket.update({ responder_id: 1 });
		});
		return new Response(204, {}, {});
	});

	server.put('api/_/tickets/:id/detach-asset', {}, 204);
	server.put('api/_/tickets/:id/replace_asset', {}, 204);
	server.put('/api/_/tickets/:id/associate_assets', function () {
      return { associated_assets: [] }
    });

  server.put('/api/_/tickets/:id/associate-impacted-services', function (schema, request) {
    let { item_ids } = JSON.parse(request.requestBody);
    let impactedService = A(schema.db.services).findBy('display_id',item_ids[0]);

    return {
      associated_impacted_services: [{
        id: 1,
        service: impactedService
      }]
    }
  });

	server.put('/api/_/tickets/unwatch_multiple', () => {
		// ticket is added to helpdesk subscriptions table, so return 204 alone
		return new Response(207, {}, {});
	});

	server.put('/api/_/tickets/:id/close', (schema, request) => {
		schema.tickets.find(request.params.id).update('status', 5);
		return new Response(204, {}, {});
	});

	server.post('/api/_/tickets/close_multiple', (schema, request) => {
		let { ids } = JSON.parse(request.requestBody);
		ids.forEach(id => {
			schema.tickets.find(id).update('status', 5);
		});
		return new Response(204, {}, {});
	});

	server.post('/api/_/tickets/:id/generate-article-summary', (schema, request) => {
		let req = JSON.parse(request.requestBody);
		if (req.target_lang !== 'en') {
			return ({
				generated_text: 'voorbeeld gegenereerde tekst',
				articles_used: [{ "id": "1" }, { "id": "2" }]
			})
		} else {
			return {
				generated_text: 'sample generated text',
				articles_used: [{ "id": "1" }, { "id": "2" }]
			};
		}
	});

	server.get('/api/_/requested_items/:id', (schema, request) => {
		const { id } = request.params;
		const requestedItem = A(schema.db.requestedItems).find(id);
		return { requested_item: requestedItem };
	});

	server.get('/api/_/requested_items/:id/edit', (schema, request) => {
		const { id } = request.params;
		const requestedItem = A(schema.db.requestedItems).find(id);
		return { requested_item: requestedItem };
	});

	server.put('/api/_/tickets/:srId/requested_items/:item_id', (schema, request) => {
		const body = JSON.parse(request.requestBody);

		const requestedItem = A(schema.requestedItems).find(request.params.item_id);
		let customFields = {...requestedItem.custom_fields} || {};
		requestedItem.update({ ...body });
        const flattenFields = (fields = []) => {
            const out = [];
            const visit = (f) => {
                out.push(f);
                if (Array.isArray(f.sections)) {
                    f.sections.forEach(sec => (sec.fields || []).forEach(visit));
                }
            };
            (fields || []).forEach(visit);
            return out;
        };

        const allFields = flattenFields(requestedItem.item?.custom_fields || []);
        allFields.forEach((field) => {
            if (field.field_type === 'custom_attachment') {
                requestedItem.custom_fields[field.name] = customFields[field.name] || [];
            }
        });
		return { requested_item: requestedItem };
	});

	server.get('/api/_/tickets/:id/impacted-services', (schema, request) => {
		const { id } = request.params;
		if(server.internalServerError){
      return new Response(500, {}, ERRORS.server_error);
    } else if (id === '27') {
			return {
				associated_impacted_services: impactedServices
			};
		} else {
			return {
				associated_impacted_services: [],
			};
		}
	});

	server.get('/search/autocomplete/requesters', (schema, request) => {
		let results = requesters.requesters;
		const { q, qf } = request.queryParams;
		if (q) {
			results = results.filter((requester) =>
				requester[qf || 'value'].includes(q)
			);
		}
		return { results: results };
	});

	server.get('/itil/departments/user_departments', () => departments);

	// Used in alert details page for association tab
	server.get('/api/_/tickets/:ticket_display_id', (schema, request) => {
		const { ticket_display_id } = request.params;
		let includeParam = request.queryParams?.include?.split(',') || '';
		const ticket = A(schema.db.tickets).findBy('display_id', +ticket_display_id);

		includeParam?.includes('stats') && (ticket.stats = MOCK_TICKET_STATS);

		return { ticket };
	});

	server.get('/api/_/tickets', (schema, request) => {
		let filter = request.queryParams.filter;
		let queryHash = request.queryParams.query_hash;

		let allTickets = A(schema.db.tickets);
		let validTickets = allTickets.filter(({spam, deleted}) => (!spam && !deleted));
		let tickets = [];

		// Filter checks
		if (filter) {

			// Default filters
			switch (filter) {
				case 'spam':
					tickets = allTickets.filterBy('spam', true); break;
				case 'deleted':
					tickets = allTickets.filterBy('deleted', true); break;
				case 'all_tickets':
					tickets = validTickets; break;
				case 'unresolved':
					tickets = validTickets.filter(({ status }) => ![4,5].includes(status)); // not resolved, not closed, pending, open
					break;
				case 'service_requests':
					tickets = validTickets.filter(({ type }) => type === 'Service Request'); break;
				default:
					tickets = validTickets.filter(({ type }) => type === 'Incident'); break;
			}

			// Custom filters or Hidden filters reach here
			if (!defaultTicketFilters.includes(filter) && !queryHash) {
				let filterData;
				if (hiddenTktFilters.includes(filter)) {
					filterData = hiddenTktFiltersData[filter];
				} else {
					filterData = schema.db.ticketFilters.where(f => f.id === filter)[0];
				}
				queryHash = filterData?.query_hash;
			}
		} else {
			tickets = allTickets;
		}

		// Query hash checks
		if (queryHash) {
			let arr = typeof queryHash === 'string' ? JSON.parse(queryHash) : queryHash;

			let statusQuery = A(arr).findBy('condition', 'status');
			if (statusQuery) {
				tickets = statusQuery.value.includes('2') ? A(tickets).filterBy('status', 2) : tickets; 		// Status = Open
			}

			let priorityQuery = A(arr).findBy('condition', 'priority');
			if(priorityQuery){
				tickets = priorityQuery.value.includes('4') ? A(tickets).filterBy('priority', 4) : tickets; // Priority = Urgent
			}

			let impactQuery = A(arr).findBy('condition', 'impact');
			if(impactQuery){
				tickets = impactQuery.value.includes('3') ? A(tickets).filterBy('impact', 3) : tickets; 		// Impact = High
			}

			let urgencyQuery = A(arr).findBy('condition', 'urgency');
			if(urgencyQuery){
				tickets = urgencyQuery.value.includes('2') ? A(tickets).filterBy('urgency', 2) : tickets; 	// Urgency = Medium
			}

			let assetQuery = A(arr).findBy('condition', 'asset_id');
			if (assetQuery) {
				tickets = A(tickets).filterBy('assoc_asset_id', assetQuery.value[0]);
			}
		}

		let orderBy = request.queryParams.order_by;
		let orderType = request.queryParams.order_type;

		function sortTickets(tickets, by) {
			return orderType === 'desc' ? tickets.sort((x, y) => y[by] - x[by]) : tickets.sort((x, y) => x[by] - y[by]);
		}

		if(orderBy === 'priority') {
			tickets = sortTickets(tickets, orderBy)
		}

		let totalTicketCount = tickets.length;

		 // Only count response
		if (request.queryParams.only == 'count') {
			return {
				tickets: [],
				count: totalTicketCount,
			};
		}

		// Pagination checks
		let per_page = request.queryParams.per_page || DEFAULT_PER_PAGE;
		let offset = request.queryParams.offset;
		let includeParam = request.queryParams?.include?.split(',') || '';
		let from, to;

		if (offset) {
			from = offset || 0;
			to = from + +per_page;
		} else {
			let pageNo = request.queryParams.page || 1;

			from = per_page * (pageNo - 1);
			to = per_page * pageNo;
		}

		tickets = tickets.slice(from, to);

		// Side load necessary data if required
		// Association ids need to be in underscore-case, just like any other model attr, for them to work as expected
		tickets.forEach((_ticket, i) => {
			_ticket.responderId && (tickets[i].responder = schema.agents.find(_ticket.responderId));
			_ticket.responder_id = _ticket.responderId;
			delete _ticket.responderId;

			_ticket.requesterId && (tickets[i].requester = schema.requesters.find(_ticket.requesterId));
			_ticket.requester_id = _ticket.requesterId;
			delete _ticket.requesterId;

			includeParam?.includes('stats') && (_ticket.stats = MOCK_TICKET_STATS);
		});

		return {
			tickets,
			meta: {
				count: totalTicketCount,
				has_next: to < totalTicketCount,
				editable_ids: filter === 'archived_tickets' ? [] : [...A(tickets).mapBy('id')],
			},
		};
	});

	server.post('/api/_/tickets', (schema, request) => {
		const ticketData = JSON.parse(request.requestBody);
		const ticket = schema.create('ticket', { ...ticketData });
		if (!ticket.description) return new Response(500, {}, {});
		return ticket;
	});

	server.put('/api/_/tickets/:id',() => {})

	server.get('/api/_/tickets/:id/child-tickets', () => ({
		child_tickets: childTickets,
	}));

	server.get('/api/_/tickets/:id/similar-ticket-suggestions', (schema, request) => {
		let response = similarIncidents[request.params.id];
		if (response) {
			return response;
		}
		// No similar ticket
		return {
			similar_ticket_suggestions: {
				resolved: [],
				unresolved: [],
			}
		};
	});

	server.get('/api/_/tickets/:id/freddy-suggestions', schema => ({
		articles: schema.db.articles.slice(0, 3),
		filtered_articles: { agent: [{ id: 1 }], requester: [{ id: 1 }] }
	}));
	
	server.get(
		`api/_/tickets/:id/child_tickets_count`,
		() => ({
			"incident":1,
			"major_incident":0,
			"service_request":0}
		)
	);

	server.get('/api/_/tickets/:id/suggest/initiating-change', (schema, request) => {
		let response = initiatingChanges[request.params.id];
		if (response) {
			return response;
		}
		return {
			initiating_change_suggestions: {
				closed: []
			}
		};
	});

	server.get(
		'/api/_/tickets/:id/suggest/initiating-change/preview',
		(schema, request) => {
			if (server.emptySuggestions) {
				return [];
			} else if (server.internalServerError) {
				return new Response(500, {}, ERRORS.server_error);
			}
			const { ids } = request.queryParams;
			const changeIds = ids.split(',').map(Number);

			return {
				changes: changeIds.map((id) => {
					return schema.changes.find(id);
				}),
			};
		}
	);

	server.get('/api/_/tickets/:id/similar-ticket-details', (schema, request) => {
		let ticketIds = request.queryParams.ticket_ids.split(',').map(id => parseInt(id));
		let response = similarIncidentsInfo.filter(i => ticketIds.includes(i.id));

		return response;
	});

	// associations
	server.get('/api/_/tickets/:id/problems', () => ({
		problems: [associatedProblem[0]],
		requesters: requester,
		meta: {
			total_items: 1,
			total_pages: 1,
			current_page: 1,
		},
	}));

	server.get('/api/_/tickets/:id/changes', () => ({
		changes: [associatedChange[0]],
		requesters: requester,
		meta: {
			total_items: 1,
			total_pages: 1,
			current_page: 1,
		},
	}));

	server.get('/api/_/tickets/:id/purchase-orders', () => ({
		purchase_orders: purchaseOrders,
		meta: {
			total_items: 11,
			total_pages: 2,
			current_page: 1,
			per_page: 10,
		},
	}));

	server.post('/api/_/ticket/:id/purchase_orders', (schema, request) => {
		const params = JSON.parse(request.requestBody);
		return {
			purchase_orders: purchaseOrders.filter(po => params.purchase_order_ids.includes(po.id))
		}
	});

	server.get('/api/_/tickets/:id/unassociated-pos', () => ({
		purchase_orders: purchaseOrders,
		meta: {
			total_items: purchaseOrders.length,
			total_pages: parseInt(purchaseOrders.length / 10),
			current_page: 1,
			per_page: 10,
		},
	}));

	server.put('/api/_/tickets/:id/problems/:problem_id', () => {});
	server.put('/api/_/tickets/:id/changes/:change_id', () => {});

	server.post('/api/_/tickets/:id/create_child_ticket', (schema, request) => {
		const childTicketData = JSON.parse(request.requestBody);
		const childTicket = schema.create('ticket', { ...childTicketData });
		return new Response(201, {}, { child_ticket: childTicket?.attrs });
	});

	server.post('/api/_/tickets/:id/create_parent_ticket', (schema, request) => {
		const parentTicketData = JSON.parse(request.requestBody);
		const parentTicket = schema.create('ticket', { ...parentTicketData });
		return new Response(201, {}, { parent_ticket: parentTicket?.attrs });
	});

	server.post('/api/_/requesters', (schema, request) => {
		const requesterData = JSON.parse(request.requestBody);
		const isRequesterExists = A(schema.db.requesters).findBy('email', requesterData.primary_email);

		if(isRequesterExists) {
			return new Response(
				409, {}, {
				description: 'Validation failed',
				errors: [{
					code: 'duplicate_value',
					field: 'primary_email',
					message: 'A user with this email address already exists.'
				}]
			})
		}
		const requester = schema.create('requester', { ...requesterData });
		return requester;
	});

	server.put('api/_/tickets/move_workspace', (schema, request) => {
		const req = JSON.parse(request.requestBody);
		const ids = req.ids.split(',');
		let failedIds = [];
		ids?.forEach(id => {
			let ticket = schema.tickets.find(id);
			if(ticket?.type == 'Major Incident') {
				failedIds.push(id);
			}
		});
		if(failedIds.length) {
			return {
				failed_items: failedIds
			}
		}
		else {
			return new Response(204, {}, {});
		}
	})

  server.put('api/_/tickets/:id/move_workspace', () => {
    return new Response(204, {}, {});
  })

	server.post('/api/_/merge_tickets/merge', (schema, request) => {
		let req = JSON.parse(request.requestBody);

		let target = req.target.ticket_id;
		let source = req.source.ticket_ids;

		const getResponse = (count, target, source) => ({
			count,
			target: { ticket_id: target },
			source: { ticket_ids: source },
		});

		if (source.length === 1) {
			// mrege 1 target & 1 source
			return getResponse(source, target, source);
		} else if (source.length === 2) {
			// mrege 1 target & 2 source
			return getResponse(source, target, source);
		} else if (source.length === 3) {
			// reject 1 source
			return getResponse(source.length - 1, target, [source.pop()]);
		} else if (source.length === 4) {
			// reject all source
			return new Response(
				400,
				{},
				{
					...getResponse(0, target, []),
					errors: [{ message: 'No permission for source tickets' }],
				}
			);
		} else if (source.length === 5) {
			// reject target
			return new Response(
				400,
				{},
				{
					...getResponse(source, null, source),
					errors: [{ message: 'No permission for target ticket' }],
				}
			);
		} else if (source.length === 6) {
			// reject target & all source
			return new Response(
				400,
				{},
				{
					...getResponse(0, null, []),
					errors: [
						{ message: 'No permission for target ticket' },
						{ message: 'No permission for source ticket' },
					],
				}
			);
		} else if (source.length === 7) {
			return new Response(500, {}, {});
		}
	});

	server.post('/api/_/merge_tickets/complete_merge', (schema, request) => {
		let tickets = JSON.parse(request.requestBody);
		return Object.assign(tickets, { count: tickets.source.ticket_ids.length });
	});

	server.get('/api/_/requester-fields/meta', () => {
		return { department_field_required: false };
	});

	server.get('/api/_/ticket_filters', (schema) => {
		let models = schema.ticketFilters.all().models;
		return {
			ticket_filters: models,
			meta: { editable_filter_ids: models.map((m) => m.id) },
		};
	});

	server.put('/api/_/ticket_filters/:id', (schema, request) => {
		const payload = JSON.parse(request.requestBody);
		const filter = schema.ticketFilters.find(request.params.id);
		filter.update(payload);
		return filter;
	});

	server.delete('/api/_/ticket_filters/:id', (schema, request) => {
		const filter = schema.ticketFilters.find(request.params.id);
		filter.destroy();
		return new Response(204, {}, {});
	});

	server.get('/api/_/ticket_filters/:id', (schema, request) => {
		const filterId = request.params.id;
		const isHidden = hiddenTktFilters.includes(filterId);

		return { ticket_filter: isHidden ? hiddenTktFiltersData[filterId] : schema.ticketFilters.find(filterId) };
	});

	server.post('/api/_/ticket_filters', (schema, request) => {
		const filterData = JSON.parse(request.requestBody);
		return schema.create('ticket-filter', { ...filterData, visibility: 1, id: 3 }); // all agents visibility
	});

	server.get('/api/_/tickets/agent_groups', () => {
		agents.forEach((agent) => (agent.name = agent.value));
		return { groups, agents };
	});

	server.get('/api/_/scenario_automations', (schema) => {
		return { scenario_automations: schema.db.scenarioAutomations };
	});

	server.get('/api/_/tickets/:id/associated_assets', (schema) => {
		let assetList = schema.associatedAssets.all();
		return assetList;
	});

	// Fulfillment endpoints moved to fulfillment.js

	server.put('/api/_/tickets/:id/detach_asset', () => {});

	server.get('/api/_/tickets/:id/csat_response', () => {
		return null;
	});

	server.get('/api/_/tickets/:id/approvals/query-approval', () => {
		return { id: 100 };
	});

	server.get('/api/_/tickets/:id/update-properties', () => {
		return { success: true };
	});

	server.post('/api/_/tickets/:id/reply_draft', async () => {
		return { success: true };
	});

	server.get('/api/_/tickets/:id/approvals', (schema, request) => {
		const { id } = request.params;
		let resp = [];
		if (id === '369') {
			resp = [];
			return { resp };
		}
		resp = approvals.filter(function (value, index) {
			return [0, 1, 2, 3].indexOf(index) == -1;
		});
		return { approvals: resp };
	});

	server.put('/api/_/tickets/quick_action', async (schema, request) => {
		let requestBody = JSON.parse(request.requestBody);
		let ticket = schema.tickets.find(requestBody.id);
		switch (requestBody.assign) {
			case 'priority':
				ticket.update({ priority: requestBody.value });
				break;
			case 'status':
				ticket.update({ status: requestBody.value });
				break;
			case 'agent_group':
				//Need to write assign to logic
				ticket.update({ responder_id: requestBody.sub_value });
				break;
		}
		return ticket;
	});

	server.put('/api/_/tickets/:id/unspam', async () => {
		// let ticket = schema.tickets.find(request.params.id);
		// ticket.update({ spam: false });
		return new Response(204, {}, {});
	});

	server.post('/api/_/tickets/unspam_multiple', async (schema, request) => {
		const { ids = [] } = JSON.parse(request.requestBody);
		return new Response(200, {} , {
			'meta': {
				"requester_ids": []
			},
			'success': {
				'ids': [ ...ids ]
			},
			'errors': []
		});
	});

	server.put('/api/_/tickets/:id/spam', async () => {
		return new Response(204, {}, {});
	});

	server.post('/api/_/tickets/spam_multiple', async (schema, request) => {
		const { ids = [] } = JSON.parse(request.requestBody);
		return new Response(200, {} , {
			'meta': {
				"requester_ids": []
			},
			'success': {
				'ids': [ ...ids ]
			},
		});
	});

	server.put('/api/_/tickets/:id/restore', async () => {
		// let ticket = schema.tickets.find(request.params.id);
		// ticket.update({ deleted: false });
		return new Response(204, {}, {});
	});

	server.put('/api/_/tickets/restore_multiple', async () => {
		return new Response(204, {}, {});
	});

	server.delete('/api/_/tickets/delete_forever', () => {}, 204);
	server.delete('/api/_/tickets/delete_multiple', () => {}, 204);

	server.get('/api/_/tickets/:id/reply-template', async (schema, request) => {
		return A(replyTemplates).find(
			(x) => x.reply_template.id === +request.params.id
		);
	});

	server.get('/api/_/tickets/:id/parent_ticket', async () => {
		return parentTicket;
	});

	server.get('/api/_/closure-rules', async () => {
		return {
			closure_rules: {
				ticket: {
					incident: {
						closed: [
							'check_ticket_time_tracker',
							'check_child_tickets_closed_or_resolved',
						],
					},
				},
			},
		};
	});

	server.post('/api/_/tickets/:id/reply_draft', async () => {
		return new Response(204, {}, {});
	});

	server.get('/api/_/tickets/:id/mappings', async () => {
		return eobTickets;
	});

	// star a filter
	server.put('api/_/ticket_filters/:id/star', async (schema, request) => {
		return {
			starred_ticket_filters: [request.params.id],
		};
	});

	// unstar a filter
	server.put('api/_/ticket_filters/:id/unstar', async () => {
		return {
			starred_ticket_filters: [],
		};
	});

	server.delete('/api/_/tickets/:id', () => {}, 204);
	server.delete('/api/_/tickets/empty_trash', () => {}, 204);

	//======SERVICE REQUESTS Endpoints======

	//get requested Items of SR
	server.get('/api/_/tickets/:srId/requested_items', (schema, request) => {
		let srId = request.params.srId;
		let requestedItems = A(schema.db.requestedItems).filterBy(
			'service_request_id',
			+srId
		);

		return { requested_items: requestedItems };
	});

	//post requested Items of SR - add additional req item
	server.post('/api/_/tickets/:srId/requested_items', (schema, request) => {
		let requestBody = JSON.parse(request.requestBody);
		requestBody.id = 100;
		requestBody.item = A(schema.db.serviceItems).findBy(
			'display_id',
			+requestBody.item_id
		);
		requestBody.service_request_id = request.params.srId;
		requestBody.stage = { id: 1, name: 'Requested' };

		requestBody.attachments = [schema.attachments.first()];
		schema.requestedItems.create(requestBody);

		let req_item = A(schema.db.requestedItems).findBy('id', '100');
		return { requested_item: req_item };
	});

	//view more info
	server.get('/api/_/tickets/:srId/requested_items/:id', (schema, request) => {

		if(request.params.id.includes('d42-')) {
			let response = {
				...requestedItemsList[0],
				id: request.params.id,
				esign_document: true,
				item: {
					...requestedItemsList[0].item,
					item_type: { id: 102, name: "permanent" }
				},
			};
	
			switch(request.params.id) {
				case 'd42-lookup':
					return {
						requested_item: {
							...response,
							custom_fields: {
								device_field: {
									id: 123,
									text: 'D42 Device Name',
									name: 'Device Name (should not display)'
								}
							},
							item: {
								...response.item,
								custom_fields: [
									{
										id: 1,
										item_id: response.item.id,
										name: 'device_field',
										label: 'Device Field',
										field_type: 'custom_lookup_bigint',
										field_options: {
											data_source: '12' // D42 Devices data source
										}
									}
								]
							}
						}
					};
				case 'd42-multi-lookup':
					return {
						requested_item: {
							...response,
							custom_fields: {
								devices_field: [
									{ id: 1, text: 'Device 1', name: 'Device 1 Name (should not display)' },
									{ id: 2, text: 'Device 2', name: 'Device 2 Name (should not display)' }
								]
							},
							item: {
								...response.item,
								custom_fields: [
									{
										id: 3,
										item_id: response.item.id,
										name: 'devices_field',
										label: 'Devices Field',
										field_type: 'custom_multi_lookup',
										field_options: {
											data_source: '12' // D42 Devices data source
										}
									}
								]
							}
						}
					};
			}
		}

		let srId = request.params.srId;
		let requestedItems = A(schema.db.requestedItems).filterBy(
			'service_request_id',
			+srId
		);
		let reqItem = requestedItems.find((x) => x.id === request.params.id);

		if (request.queryParams?.view == 'more_info') {
			return { requested_item: reqItem };
		}
	});

	server.get('/api/_/tickets/:srId/requested_items/:id/edit', (schema, request) => {
		let srId = request.params.srId;
		let requestedItems = A(schema.db.requestedItems).filterBy('service_request_id', +srId);
		let reqItem = requestedItems.find((x) => x.id === request.params.id);

		return { requested_item: reqItem };
	});

	// delete requested Item
	server.delete(
		'/api/_/tickets/:srId/requested_items/:id',
		(schema, request) => {
			let { id } = request.params;

			schema.db.requestedItems.remove(id);
		}
	);

	server.patch(
		'/api/_/tickets/:srId/requested_items/:id/update_stage',
		(schema, request) => {
			const { id } = request.params;
			const requestedItem = schema.requestedItems.find(id);
			let updatedStageId = JSON.parse(request.requestBody).stage;

			requestedItem.update({
				stage: {
					id: updatedStageId,
					name: REQUESTED_ITEM_STAGE_VALUE_BY_KEY[updatedStageId],
				},
			});
			if (server.serverError) {
				return new Response(400, {}, {errors: []})
			}
			return { requestedItem };
		}
	);

	server.get('/api/_/tasks/due_by_value', () => {
		return { due_time: new Date() };
	});

	//suggested tickets in add child ticket/sr slider
	server.get('/api/_/tickets/:id/suggest_child_tickets', (schema, request) => {
		let term = request.queryParams?.search_term?.toLowerCase();
		let tickets = A(schema.db.tickets).filter(
			(tkt) => tkt.subject.toLowerCase().indexOf(term) >= 0
		);

		return {
			search_results: tickets,
		};
	});

	//suggested tickets in add parent ticket/sr slider
	server.get('/api/_/tickets/:id/suggest_parent_tickets', (schema, request) => {
		let term = request.queryParams?.search_term?.toLowerCase();
		let tickets = A(schema.db.tickets).filter(
			(tkt) => tkt.subject.toLowerCase().indexOf(term) >= 0
		);

		return {
			search_results: tickets,
		};
	});

	server.get('/api/_/tickets/:id/solutions', () => articles);

	server.get('/api/_/tickets/:ticketId/solutions/:id', async (schema, request) => {
		let articleId = parseInt(request.url.split('solutions/')[1]);
		let articleToSend = articles.find(article => article.id === articleId);

		return { article: articleToSend };
	});

	//associate existing sr to an sr
	server.post('api/_/tickets/:id/associate-child-tickets', () => {
		return new Response(204, {}, {});
	});

	//associate parent sr to an existing sr
	server.post('/api/_/tickets/:id/associate-parent-ticket', { success: true }, 200);

	//======SERVICE REQUESTS Endpoints - end ======

	server.post('/api/_/tickets/:id/watch', () => {});
	server.put('/api/_/tickets/:id/unwatch', () => {});
	server.delete('/api/_/tickets/:id/unwatch', () => {});
	server.get('/api/_/tickets/:id/watchers', () => {});

	server.get('api/_/ticket/:id/time_entries', () => ({ time_entries: [] }));

	server.get('/api/_/tickets/:id/adjacent_tickets', (schema, request) => {
		let ticketId = +request.params.id;
		return { previous_ticket: ticketId - 1, next_ticket: ticketId + 1 };
	});

	server.get('api/_/tickets/:id/freddy_suggestions', async (schema, request) => {
		if (request.params.id === '32') {
			return {};
		}
		return freddyTickets;
	});

	server.put('api/_/tickets/:id/suggestion_feedback', async () => {
		return suggestionFeedback;
	});

	server.post('api/_/tickets/export', async () => {
		return new Response(204, {}, {});
	});

	server.put('api/_/tickets/execute_scenario', () => {
		return new Response(204, {}, {});
	});

	server.put('api/_/tickets/:id/outgoing-email-failures/dismiss', (schema, request) => {
		if (request.params.id === '13') {
			return new Response(500, {}, {});
		}
		else {
			schema.db.outgoingEmailFailures.remove(1);
			return new Response(204, {}, {});
		}
	});

	server.get('/api/_/tickets/headers', () => {
		return { headers: ticketTableHeaders };
	});

	server.get('/api/_/ticket-association-fields', () => {
		return ticketAssociationFields;
	});

	// Helper function for ITAM autocomplete endpoints
	const createItamAutocompleteHandler = (entityType, entityName) => {
		return (schema, request) => {
			const advanced = request.queryParams.advanced;
			const ids = advanced?.match(/id in \(([^)]+)\)/);
			
			if (ids) {
				const idArray = ids[1].split(',').map(id => parseInt(id.trim()));
				return {
					results: idArray.map(id => ({ 
						id, 
						text: `${entityName} ${id}`, 
						url: `/${entityType}/${id}` 
					}))
				};
			}
			return { results: [] };
		};
	};

	// ITAM autocomplete endpoints for advanced filters
	server.get('/api/_/itam/device/autocomplete', createItamAutocompleteHandler('device', 'Device'));
	server.get('/api/_/itam/businessservicetype/autocomplete', createItamAutocompleteHandler('businessservicetype', 'Business Service Type'));

	server.post('api/_/tickets/headers', (schema, request) => {
		let { columns, frozen_columns } = JSON.parse(request.requestBody);

		if(!frozen_columns.length) {
			frozen_columns = ['ticket_subject', 'assigned_to', 'requester', 'display_id'];
		}

		const response = [];

		ticketTableHeaders.forEach((header) => {
			let temp = { ...header };
			if (columns[header.name]) {
				temp.position = columns[header.name];
			}
			temp.selected = columns[header.name] ? true : false;
			temp.frozen = frozen_columns.includes(header.name);
			temp.fixed = frozen_columns.includes(header.name);

			if (temp.nested) {
				temp.nested = temp.nested.map((nestedHeader) => {
					return {
						...nestedHeader,
						selected: columns[nestedHeader.name] ? true : false,
						frozen: frozen_columns.includes(nestedHeader.name),
					};
				});
			}

			response.push(temp);
		});

		return { headers: response };
	})

	server.put('api/_/tickets/set_view_preference', () => {
		return;
	})

	server.get('api/_/collaboration/threads', () => {
		return msTeamsCollaboration;
	})

	server.get('api/_/servicebot/channel-user' , () => {
		return { ms_teams: { status: '1', version: '4' } }
	})

	server.post('/api/_/tickets/:id/generate-ticket-summary', () => {
		return { generated_text: faker.lorem.sentences() };
	});

	server.post('/api/_/tickets/:id/generate-resolution-notes', () => {
		return { generated_text: faker.lorem.sentences() };
	});

	server.get('api/_/ws/:ws_id/csat/token', () => {
		return { survey_token: "token" };
	});

	server.get('/api/_/ws/:ws_id/satisfaction-surveys', (schema) => {
		return {
			surveys: schema.db.surveys,
			_links: {}
		 };
	});

	server.get('/api/_/ws/:ws_id/satisfaction-surveys/search', (schema) => {
		return {
			surveys: schema.db.surveys,
			_links: {}
		 };
	});

	server.get('/api/_/ws/:ws_id/satisfaction-surveys/:id/email-embed', () => {
		return `<h1>Mock Survey 1</h1>`;
	});

	server.post('/api/_/ws/:ws_id/survey-triggers', (schema, request) => {
		const payload = JSON.parse(request.requestBody);
		if (payload.survey_id) {
			payload.survey = schema.surveys.find(payload.survey_id);
		}
		payload.workspace_id = request.params.ws_id;
		const trigger = schema.create('survey-trigger', { ...payload });
		return new Response(201, {}, { survey_trigger: trigger });
	});

	server.get('/api/_/ws/:ws_id/surveys/filter_component_source_data', () => {
		return [
			{
				"name": "current_user",
				"choices": requesterFormFields
			}
		]
	});

	server.get('api/_/ws/:ws_id/satisfaction-surveys/:id', (schema, request) => {
		let { id } = request.params;
		let survey = schema.surveys.find(id);
		return {
			survey: survey
		}
	});

	server.get('api/_/ws/:ws_id/survey-triggers', (schema, request) => {
		let queryHash = request.queryParams.query_hash;
		let wsId = request.params.ws_id

		let allTriggers = A(schema.db.surveyTriggers).filterBy('workspace_id', wsId);

		// Query hash checks
		if (queryHash) {
			let arr = typeof queryHash === 'string' ? JSON.parse(queryHash) : queryHash;

			let typeQuery = A(arr).findBy('condition', 'trigger_type');
			if (typeQuery) {
				allTriggers = A(allTriggers).filterBy('trigger_type', typeQuery.value);
			}

			let nameQuery = A(arr).findBy('condition', 'name');
			if (nameQuery) {
				allTriggers = A(allTriggers).filterBy('name', nameQuery.value);
			}
		}

		return {
			survey_triggers: allTriggers,
			meta: {
				count: allTriggers.length
			}
		}
	});

	server.get('api/_/ws/:ws_id/survey-triggers/:id', (schema, request) => {
		let { id } = request.params;
		let trigger = schema.surveyTriggers.find(id);
		return {
			survey_trigger: trigger
		}
	});

	server.put('api/_/ws/:ws_id/survey-triggers/:id', (schema, request) => {
		let { id } = request.params;
		let trigger = schema.surveyTriggers.find(id);
		trigger.update();

		return {
			survey_trigger: trigger
		}
	});

	server.patch('api/_/ws/:ws_id/survey-triggers/:id/quick-assign', (schema, request) => {
		let { id } = request.params;

		let trigger = schema.surveyTriggers.find(id);
		trigger.update({ active: !trigger.active });

		return {
			survey_trigger: trigger
		}
	});

	server.patch('api/_/ws/:ws_id/survey-triggers/reorder', () => {
		return new Response(204, {}, {});
	});


	server.patch('api/_/ws/:ws_id/survey-triggers/delete-channels', () => {
		return new Response(204, {}, {});
	});

	server.delete('api/_/ws/:ws_id/survey-triggers/:id', (schema, request) => {
		let { id } = request.params;
		let trigger = schema.surveyTriggers.find(id);

		trigger.destroy();
		return new Response(204, {}, {});
	});

	server.post('/api/_/tickets/:id/oncall-responders', (schema, request) => {
		if(server.internalServerError){
      return new Response(500, {}, ERRORS.server_error);
    }
		const requestBody = JSON.parse(request.requestBody);
		const groupNotifications = requestBody.group_ids.map(group => {
			return {
				group_id: group,
				schedule_id: 2,
				status: {
					id: 1, 
					name: 'Pending'
				},
				responder_group: true,
				updatedBy: 0,
				updatedAt: null,
				acknowledgedBy: 0,
				acknowledgedAt: null,
				shifts: []
			}
		});

		const agentNotifications = requestBody.user_ids.map((agent, index) => {
			return {
				id: index,
				user: {
					id: agent,
					name: ''	
				},
				status: {
					id: 1, 
					name: 'Pending'
				},
				updatedBy: 0,
				updatedAt: null,
				acknowledgedAt: null,
			}
		});
		const incidentNotification = {
			incident_id: faker.random.number({ min: 0, max: 999 }),
			status: 1,
			updatedAt: (new Date()).toISOString(),
			updatedBy: 0,
			group_notifications: groupNotifications,
			agent_notifications: agentNotifications
		}

		schema.create('incident-notification', incidentNotification);

		return new Response(200, {}, {
			success: true
		});
	});

	server.get('/api/_/csat_response', () => {
		return {
			"survey_results": [
				{
					"id": 1,
					"created_at": "2024-11-12T23:49:05+12:00",
					"updated_at": "2024-11-12T23:49:05+12:00",
					"customer": {
						"email": "andrea@freshservice.com",
						"id": 1,
						"name": "Andrea"
					}
				},
				{
					"id": 2,
					"created_at": "2024-11-12T23:49:05+12:00",
					"updated_at": "2024-11-12T23:49:05+12:00",
					"customer": {
						"email": "Jack@freshservice.com",
						"id": 2,
						"name": "Jack"
					}
				}
			]
		}
	});

	server.get('/api/_/csat_response/:id', () => {
		return {
			"ss_survey_result": {
				"survey": {},
				"response": {}
			}
		}
	});

	statusIncidentRoutes(server);

	server.get('/api/_/tickets/:id/linked-attachments', (schema, request) => {
		// Parse query params
		const perPage = parseInt(request.queryParams.per_page, 10);
		const page = parseInt(request.queryParams.page, 10);
		const attachableTypes = request.queryParams.attachable_type || [];
		const requestedItemIds = request.queryParams.requested_item_ids || [];
		const from = (page - 1) * perPage;
		const to = from + perPage;
		let attachments = schema.attachments.all().models.map(a => a.attrs);
		// Filter attachments based on query params
		if(!server.getAllAttachments) {
			attachments = attachments.filter(attachment => 
				attachableTypes.includes(attachment.attachable_type) || requestedItemIds.includes(attachment.parent_id)
			);
		}

		return {
			attachments: attachments.slice(from, to),
			meta: { 
				count: attachments.length, 
				page, 
				per_page: perPage, 
				has_next: to < attachments.length
			}
		};
	});
	

	server.put('/api/_/agents/:id/entity-per-page', {}, 200);
	server.get('/api/_/tickets/:id/eval-sr-rule', () => { return {requested_item_ids: []} });

	server.get('/api/_/users/:id/requested-documents', () => {
		return {
			meta: {
				current_page: 1,
				per_page: 10,
				total_pages: 1,
				total_entries: 1,
			},
			requested_documents: [
				{
					name: 'sample_doc_template_February_2025.pdf',
					type: 'application/pdf',
					canonical_url: 'https://localhost.freshservice-dev.com/helpdesk/attachments/2',
					id: 2,
					created_at: '2025-02-25T15:43:36+05:30',
					attachment: {
						active: true,
						id: 2,
						name: 'sample_doc_template_February_2025.pdf',
						attachment_url: '/helpdesk/attachments/2',
						content_type: 'application/pdf',
						canonical_url: 'https://localhost.freshservice-dev.com/helpdesk/attachments/2',
						has_access: true,
						canonical_path: '/helpdesk/attachments/2',
						attachable_type: 'Helpdesk::Note',
						parent_id: 7,
						uploaded_by: 'Support',
					},
					service_request: {
						display_id: 7,
						subject: 'Request for Support : Service Item 3',
						human_display_id: 'SR-7',
						workspace_id: 2,
					},
				},
			],
		};
	});
}

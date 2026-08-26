import { A } from '@ember/array';

import boards from 'freshservice/mirage/fixtures/boards';

const DEFAULT_PER_PAGE = 30;

export default function boardRoutes(server) {

	server.get('/api/_/boards', () => {
		return { 'boards': boards };
	});

	server.get('/api/_/boards/:id', (schema, request) => {
		let { id } = request.params;
		let board = A(schema.db.boards).findBy('id', id);

		return { 'board': board };
	});

	server.put("/api/_/boards/:id", async (schema, request) => {
		let board = schema.boards.find(request.params.id);
		board.update(JSON.parse(request.requestBody));
		return board;
	});

	// delete Board
	server.delete('/api/_/boards/:id', (schema, request) => {
		let {
			id
		} = request.params;

		schema.db.boards.remove(id);
	});

	server.post('/api/_/boards', (schema, request) => {
		let requestBody = JSON.parse(request.requestBody);
		requestBody.id = 1;

		//Stubbing all the other fields for the new board
		requestBody.column_type = 1,
		requestBody.column_order = [];
		requestBody.default = false;
		requestBody.editable = true;
		requestBody.group_id = null;
		requestBody.meta = {
				column_mappings: [
					{
						id: 2,
						name: "Open"
					},
					{
						id: 3,
						name: "Pending"
					},
					{
						id: 4,
						name: "Resolved"
					},
					{
						id: 5,
						name: "Closed"
					}
				]
			};
		requestBody.module_type = 1;
		requestBody.order_by = "created_at";
		requestBody.order_type = "desc";
		requestBody.wip_limit = [];

		schema.boards.create(requestBody);
		let board = A(schema.db.boards).findBy('id', "1");
		return { 'board': board };

	});

	server.get("/api/_/board-view/tickets", (schema, request) => {
		let tickets = A(schema.db.tickets);
		let totalTicketCount = tickets.length;

		if(request.queryParams.only == 'count'){
			return {
				tickets: [],
				count: totalTicketCount
			}
		}
		
		let per_page = request.queryParams.per_page || DEFAULT_PER_PAGE;
		let offset = request.queryParams.offset;
		let from, to;

		if(offset){
			from = offset || 0;
			to = from + +per_page;
		}else{
			let pageNo = request.queryParams.page || 1;

			from = per_page * (pageNo-1);
			to = per_page * (pageNo);
		} 

		tickets = tickets.slice(from, to);

		return {
			tickets,
			meta: {
				count: totalTicketCount,
				has_next: to < totalTicketCount,
				editable_ids: ['13', '12', '11', '10', '9', '8', '7', '6', '5', '4', '3', '2', '1']
			}
		};
	});
}

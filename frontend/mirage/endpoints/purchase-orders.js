import { PURCHASE_ORDERS_PER_PAGE } from 'freshservice/constants/purchase-orders/list';
import { OPEN_STATUSCODE } from 'freshservice/constants/purchase-orders/details';
import INVENTORY_PRODUCTS from "freshservice/mirage/fixtures/po-inventory-products";

export default function PurchaseOrderRoutes(server) {
	server.loadFixtures('purchase_orders');
	server.loadFixtures('purchase-order-fields');

	server.get('/api/_/purchase_orders', (schema, request) => {
		const purchaseOrders = schema.db.purchaseOrders;
		if (request.queryParams.only == 'count') {
			return {
				purchase_orders: [],
				meta: { total_count: PURCHASE_ORDERS_PER_PAGE + 1 },
			}
		}
		const response = {
			purchase_orders: purchaseOrders,
			meta: {
				total_count: purchaseOrders.length,
				total_items: purchaseOrders.length,
				total_pages: 1,
				current_page: 1
			}
		}

		return response;
	});

	server.get('/api/_/purchase_orders/:id', (schema, request) => {
		const purchaseOrder = schema.db.purchaseOrders.find(request.params.id);
		const response = {
			purchase_order: purchaseOrder,
			meta: {
				actions: [
					'status_update',
					'vendor_update',
					'update',
					'add_attachment',
					'delete_attachment',
					'add_approval',
					'delete_approval',
					'associations',
				],
				next_eligible: [25, 10]
			},
		}

		return response;
	});

	server.put('/api/_/purchase_orders/:id', (schema, request) => {
		const reqBody = JSON.parse(request.requestBody);
		const updatedPO = schema.db.purchaseOrders.update(request.params.id, reqBody);

		return {
			purchase_order: updatedPO,
			meta: { actions: [], next_eligible: [] },
		};
	});

	server.delete('/api/_/purchase_orders/:id', {}, 200);

	server.get('/api/_/purchase_order_fields', (schema) => ({ purchase_order_fields: schema.db.purchaseOrderFields }));

	server.get('/api/_/purchase_orders/:id/approvals', (schema, request) => ({
		id: +request.params.id,
		status: OPEN_STATUSCODE,
		current_level: 0,
		levels: [],
	}));

	server.get('/api/_/purchase_orders/:id/tickets', (schema) => ({
		tickets: schema.db.poAssociatedTickets,
	}));

	server.get('/api/_/purchase_orders/:id/products', () => ({
		products: INVENTORY_PRODUCTS,
	}));

	server.put('/api/_/purchase_orders/:id/move_workspace', (schema, request) => {
		const reqBody = JSON.parse(request.requestBody);
		return {
			purchase_order: {
				workspace_id: reqBody.workspace_id
			}
		}
	});

	server.get('/api/_/purchase_orders/:id/assets_summary', (schema) => ({
		assets: schema.db.poAssetSummaries.slice(1),
	}));

	server.get('/api/_/purchase_orders/:id/assets', (schema) => ({
		assets: schema.db.poAssets,
	}));

	server.post('/api/_/purchase_orders/status', () => {
		return {
			status: 'success'
		};
	});

	// Device42/ITAM API endpoints for purchase order form
	server.get('/api/_/itam/hardware/autocomplete', (schema, request) => {
		// Default mock data for hardware models
		const defaultResults = [
			{ id: '1', text: 'Dell OptiPlex 7090' },
			{ id: '2', text: 'HP EliteDesk 800 G6' },
			{ id: '3', text: 'Lenovo ThinkCentre M720q' }
		];

		// If search term is provided in query params, filter results
		const searchTerm = request.queryParams.advanced || request.queryParams.search || '';
		let results = defaultResults;

		if (searchTerm) {
			// Extract search term from advanced query if present
			const extractedTerm = searchTerm.includes('CONTAINS') 
				? searchTerm.match(/CONTAINS\+\("([^"]+)"\)/)?.[1] || searchTerm
				: searchTerm;
			
			results = defaultResults.filter(item => 
				item.text.toLowerCase().includes(extractedTerm.toLowerCase())
			);
		}

		return { results };
	});

	server.get('/api/_/itam/partmodel/autocomplete', (schema, request) => {
		// Default mock data for part models (without trailing slash)
		const defaultResults = [
			{ id: '10', text: 'Dell Memory Module 16GB DDR4' },
			{ id: '11', text: 'HP SSD 512GB NVMe' },
			{ id: '12', text: 'Lenovo Keyboard Wireless' }
		];

		// If search term is provided in query params, filter results
		const searchTerm = request.queryParams.advanced || request.queryParams.search || '';
		let results = defaultResults;

		if (searchTerm) {
			// Extract search term from advanced query if present
			const extractedTerm = searchTerm.includes('CONTAINS') 
				? searchTerm.match(/CONTAINS\+\("([^"]+)"\)/)?.[1] || searchTerm
				: searchTerm;
			
			results = defaultResults.filter(item => 
				item.text.toLowerCase().includes(extractedTerm.toLowerCase())
			);
		}

		return { results };
	});
}

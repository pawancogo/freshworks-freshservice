import Response from 'ember-cli-mirage/response';
import associateAsset from 'freshservice/mirage/fixtures/associated_assets';

/**
 * Fulfillment-related API endpoints
 * Consolidates all fulfillment endpoints from ticket.js, assets.js, purchase-orders.js, and sam.js
 */
export default function FulfillmentRoutes(server) {
	// Legacy fulfillment endpoints
	server.delete('api/_/fulfill_service_request/:id', {}, 204);

	server.get('/api/_/fulfill_service_request/:id', () => {
		let fulfilled_asset = {
			asset_state: 1,
			assigned_on: '2021-03-11T01:00:00+05:30',
			assigned_on_date: '2021-03-11',
			assigned_on_time: '01:00',
			department: { id: 1, name: 'Development' },
			department_id: 1,
			department_name: 'Development',
			id: 2,
			stage: 4,
			user: { id: 2, name: 'Andrea' },
			user_id: 2,
			user_name: 'Andrea',
		};

		return { fulfilled_asset: fulfilled_asset };
	});

	server.post("/api/_/fulfill_service_request", (_schema, request) => {
		const requestBody = JSON.parse(request.requestBody || '{}');
		
		// Handle error cases from tests
		// Error case: invalid_item_type - return error for hardware/software fulfillment when item type doesn't match
		// This simulates the backend validation that checks if item_type has been changed
		// The tests expect this error when fulfilling hardware/software RIs whose item type has been changed
		// We only return this error if explicitly requested via a flag, not for normal requests
		// Normal fulfillment requests don't include item_type in the payload, so we can't use its absence as an error indicator
		if (requestBody.requested_item_id && (requestBody.asset_ids || requestBody.asset) && requestBody.force_invalid_item_type) {
			// Check if this is a hardware fulfillment that should fail
			// Only return error if explicitly flagged
			if (requestBody.asset) {
				return new Response(400, {}, {
					"description": "Validation failed",
					"errors": [
						{
							"field": "item_type",
							"message": "invalid_item_type",
							"code": "invalid_value"
						}
					]
				});
			}
		}
		
		// Note: Error cases for invalid_item_type are handled via test-specific endpoint overrides
		// The default endpoint should return success for normal fulfillment requests
		
		// Error case: access_denied
		if (requestBody.access_denied) {
			return new Response(400, {}, { errors: [{ code: 'access_denied' }] });
		}
		
		// Error case: generic 500 error
		if (requestBody.force_error) {
			return new Response(500, {}, {});
		}
		
		// Error case: user_exist for legacy software fulfillment
		// Return user_exist when application_id is 1 and requested_item_id is 1 (for legacy tests)
		// Check for empty string or falsy license_id (component sends '' when no license)
		// Use loose equality to handle both string and number types
		const applicationId = Number(requestBody.application_id);
		const requestedItemId = Number(requestBody.requested_item_id);
		const hasLicense = requestBody.license_id && requestBody.license_id !== '';
		
		if (applicationId === 1 && requestedItemId === 1 && !hasLicense) {
			return {
				success: false,
				user_exist: true
			};
		}
		
		// Error case: user_exist with license for legacy
		if (applicationId === 1 && requestedItemId === 1 && hasLicense) {
			return {
				success: false,
				user_exist: true
			};
		}
		
		// Error case: user_exist (explicit flag)
		if (requestBody.user_exist) {
			return {
				success: false,
				user_exist: true
			};
		}
		
		return { success: true, associated_assets: [associateAsset[0]] };
	});

	// Device42 software fulfillment endpoint
	server.post('/api/_/tickets/fulfill-software', (schema, request) => {
		const payload = JSON.parse(request.requestBody || '{}');
		
		// Error case: generic 500 error (for testing error handling)
		// This is used by test "Should handle Device42 API error correctly"
		if (payload.force_error) {
			return new Response(500, {}, { errors: [{ code: 'server_error' }] });
		}
		
		// Error case: user_exist - return error for specific software_id and requested_item_id combination
		// This simulates the case where user already has the software
		// Test case: "Should show correct error message for Device42 when user already exists"
		// Note: This check must come after force_error to allow test overrides
		if (payload.software_id === 1 && payload.requested_item_id === 1) {
			return {
				success: false,
				user_exist: true
			};
		}
		
		return { success: true, associated_assets: [] };
	});

	// Device42 device fulfillment endpoint
	server.post('/api/_/tickets/fulfill-device', () => {
		return { success: true, associated_assets: [] };
	});

	// ITAM 2.0 devices endpoint (Device42)
	// Note: This endpoint can be overridden in tests for specific assertions
	server.get('/api/_/itam/2.0/devices', function() {
		// Create default device using factory
		const devices = server.createList('device42-device', 1, {
			device_id: 101,
			name: 'Device42 Laptop',
			asset_no: 'D42-001',
			department_id: 1,
			location_id: 1
		});
		
		return {
			devices: devices.map(device => device.attrs || device),
			meta: { total_count: devices.length }
		};
	});

	// Device42 software autocomplete endpoint
	server.get('/api/_/itam/software/autocomplete', (_schema, request) => {
		// Handle error case for testing (when application_id is 999 or force_error is set)
		if (request.queryParams.force_error === 'true' || 
			(request.queryParams.advanced && request.queryParams.advanced.includes('id in (999)'))) {
			return new Response(500, {}, { error: 'Internal Server Error' });
		}

		// Handle empty response case (when application_id is 123 or force_empty is set)
		if (request.queryParams.force_empty === 'true' ||
			(request.queryParams.advanced && request.queryParams.advanced.includes('id in (123)'))) {
			return { results: [] };
		}

		// Default mock data for software
		const defaultResults = [
			{ id: '20', text: 'Microsoft Office 365' },
			{ id: '21', text: 'Adobe Creative Suite' },
			{ id: '22', text: 'Google Chrome Enterprise' }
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

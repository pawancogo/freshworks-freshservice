import Response from "ember-cli-mirage/response";

const base64Pdf = `JVBERi0xLjcKJb/3ov4KMSAwIG9iago8PCAvVHlwZSAvT2JqU3RtIC9MZW5ndGggMzU1IC9GaWx0ZXIgL0Z
                   sYXRlRGVjb2RlIC9OIDggL0ZpcnN0IDQ0ID4+CnN0cmVhbQp4nN1Sy27CMBC89yvmCAdwbAgkFYoEpHCgrV
                   BCValVD27iokhgo9ip4O9rJ6Q50C/oxcruzs5jFQYPI4wDjBEG8EH9ABOMpmNM4YcebDWiCDGZsrvZDOSRy
                   z16Qg5e0j7Ilu+FtvseEpDd5SRAltzwg9ojimr8UlXSgIFsilzj3So47KR+P9qdhua68aTymBuBXnzPPOZ7
                   jDLq2Ze+OcFS5VUmSvS2+ZdR6qCRxpt+pyaNkEaDeo2ndamqE+pRChKL7yITyXoBYqtdyaU+8VLI7NI6afB
                   RZG2IvOALdbaeHZcf+kOGYEyHIXPGt27PtNEToVVVZjaEk3o4m3VqXAZXrdOpvWXjJg3sQd2nU1hZszVi5Q
                   587bpBd5TbXPRf5Vo8gTyr8sgP7bTTIBkH/Qu4nNv+DbwFci1qA2RXHIUeJOrIpcXJTOWF/XXJayHnUhddI
                   60+Tc3lGH+Jaw7L+QNsI9sZZW5kc3RyZWFtCmVuZG9iagoxMCAwIG9iago8PCAvRmlsdGVyIC9GbGF0ZURl
                   Y29kZSAvTGVuZ3RoIDI2OCA+PgpzdHJlYW0KeJy11rtKBFEMBuD+PEXKGcF/czu3VtAFO3XAQiyEXcdtxN1
                   9f3AHQRFELMxJEUjzkQMJ2ScGL6+10okp9wyl5oKudNim+7P0mi6mtFrfVZqPiWmJw7wU2lfhdp1WV0LqND
                   0n7RVVqRaDK02b9DDQ+EjTdbqc0k3a/5H8pH4hLKMFE9wgPZQojZGDiazoUYQxqlPRDKsfxPSyO9JuPLfhS
                   G9Pow3zKDxsRx9I/pu3euK/6UF/mJcUTJx6kWDCFdljCXH0WMJbhQUTuS8plDCFBBPsyLGE1YLY7WXeYbGC
                   CmLnTruDg4lS4MGENbRgQgSaQwlphhJM5AIOJrRF31fCHH5fGVR/2OTv7xsj6mVuZHN0cmVhbQplbmRvYmo
                   KMTEgMCBvYmoKPDwgL0ZpbHRlciAvRmxhdGVEZWNvZGUgL0xlbmd0aCAxNzcgPj4Kc3RyZWFtCnictc87C8
                   JAEATgfn/FlneCm7u9dyuoYKceWIiFYIxpxCT/HyQIPhqx8Ga6aT6mA0VqTIw+oUKXHDFGqykx9jXsJnCFW
                   YZquQ3YDKBwbN+MQ3wNmyVUC41sMZ+BU6DAGLwhy5hPsBcoD5hXMM+whu5H8kl9IYyjWJhQkXQqSvioyBUm
                   HFMqRRhFwaJnRyY8iHxpB2zl1IgBb0dpRCO1ErW0AvnPuvGWwgf+/u8ObGaWLWVuZHN0cmVhbQplbmRvYmo
                   KMTIgMCBvYmoKPDwgL1R5cGUgL1hSZWYgL0xlbmd0aCAzOCAvRmlsdGVyIC9GbGF0ZURlY29kZSAvRGVjb2
                   RlUGFybXMgPDwgL0NvbHVtbnMgNCAvUHJlZGljdG9yIDEyID4+IC9XIFsgMSAyIDEgXSAvSW5mbyA0IDAgU
                   iAvUm9vdCAyIDAgUiAvU2l6ZSAxMyAvSUQgWzwyZmQzYTUzMGFkOTlhZDdmYzVlNTBhZGNmMjAwZDU0Nj48
                   NGUxMzMyMmE3MTJiMmFhMDcwZTA5ZTVjNjU0YTJiOWQ+XSA+PgpzdHJlYW0KeJxjYgACJkYGfhDxiYEJyGM
                   kQPxnvPqTiYEpBKiY8ScDAGCXBUMKZW5kc3RyZWFtCmVuZG9iagpzdGFydHhyZWYKMTA1OQolJUVPRgo=`;

export default function documentTemplateRoutes(server) {

	server.get('/api/_/ws/:id/admin/document_templates', (schema, request) => {
		const page = +request.queryParams.page;
		const per_page = +request.queryParams.per_page;

		const startIndex = (page - 1) * per_page;
		const endIndex = startIndex + per_page;

		let documentTemplates;
		let hasNextPage;
		if(server.noData) {
			documentTemplates = [];
			hasNextPage = false;
		} else {
			documentTemplates = schema.db.documentTemplates.slice(startIndex, endIndex);
			hasNextPage = schema.db.documentTemplates.length > endIndex;
		}

		if(server.apiCallCountTest) {
			server.apiCallCount++;
		}
		return { document_templates: documentTemplates, meta: { has_next: hasNextPage } };
	});

	server.post('/api/_/ws/:id/admin/document_templates', (schema, request) => {
		let requestBody = JSON.parse(request.requestBody);


		let id = schema.documentTemplates.length + 1;
		let template = {id, ...requestBody};
		schema.documentTemplates.create(template);

		return new Response(200, {}, {document_template: template})
	});

	server.put('/api/_/ws/:id/admin/document_templates/:templateId', (schema, request) => {
		let params = request.params;

		let template = schema.documentTemplates.find(params.templateId);
		template.update({state: template.state ? 0 : 1 })
		template.save();

		if (server.serverError) {
			return new Response(400, {}, {errors: []})
		}

		return new Response(200, {}, {document_template: template})
	});


	server.delete('/api/_/ws/:id/admin/document_templates/:templateId', (schema, request) => {
		let params = request.params;

		schema.db.documentTemplates.remove(params.templateId);
		return new Response(204, {}, {});
	});

	server.get('/api/_/ws/:id/admin/document_templates/:templateId', (schema, request) => {
		let params = request.params;

		let documentTemplate = schema.documentTemplates.find(params.templateId);
		return { document_template: documentTemplate };
	});

	server.post('/api/_/itil_attachments', (schema, request) => {
		let attachmentData = JSON.parse(request.requestBody);
		if(attachmentData.content_file_name !== undefined) {
			attachmentData.attachment_url = 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf';
			let newAttachment = schema.itilAttachments.create(attachmentData);
			return newAttachment.toJSON();
		} else {
			return schema.itilAttachments.create(attachmentData);
		}
	});

	server.get('/api/_/itil_attachments', (schema) => {
		return new Response(200, {}, {itil_attachments: schema.db.itilAttachments })
	});

	server.get('api/_/ws/:id/admin/document_templates/extract-placeholders/:attachmentId', () => {
		let placeholderResp = {
			'placeholders': [
					'{{current.date}}',
					'{{bank_address}}',
					'{{employee.name}}',
					'{{employee.salary}}',
					'{{purpose}}'
			]
		}
		if (server.noPlaceholders) {
			placeholderResp = { placeholders: [] };
		}
		if (server.errorPlaceholders) {
			return new Response(400, {}, {errors: []})
		}
		if(server.maxPlaceholders) {
			return placeholderResp = { placeholders: Array(201).fill('{{current.date}}') };
		}
		if(server.invalidCharacterPlaceholders) {
			return new Response(422, {}, {
				errors: [
					{
						code: 'invalid_characters',
						details: [
							'{{Email<>}}'
						]
					}
				]
			});
		}
		if(server.invalidDocumentUploaded) {
			return new Response(422, {}, {
				errors: [
					{ code: 'invalid_docx' }
				]
			});
		}

		if(server.sendUpdatedPlaceholderList) {
			placeholderResp.placeholders = [
				'{{current.date}}',
				'{{bank_address}}',
				'{{employee.department}}',
				'{{employee.salary}}',
				'{{purpose}}'
			];
		}
  
		return new Response(200, {}, placeholderResp);
	});

	server.get('/api/_/document_templates/:id/fields', () => {
		const fields = {
			'fields': [
				{
					"id": "d3a4b371-e610-4ec1-95ac-57b171f25fee",
					"label": "Todays Date",
					"name": "cf_todays_date",
					"required": true,
					"position": 1,
					"type": "date_time"
				},
				{
					"id": "508a5bd9-5ec6-42e4-bf9d-bdd444cff2b9",
					"label": "Bank Name",
					"name": "cf_bank_name",
					"required": true,
					"position": 2,
					"type": "text",
					"field_options": {}
				},
				{
					"id": "b5ad2292-2e15-4c8b-b2ee-70cc7c559e32",
					"label": "Employee Name",
					"name": "cf_employee_name",
					"required": true,
					"position": 3,
					"type": "dropdown",
					"choices": [
						{
							"id": "e7735c48-e9b7-4e17-b3e1-c8582ca000af",
							"position": 1,
							"value": "First choice"
						},
						{
							"id": "645acbf6-d1ea-4c0e-8922-0df992239baa",
							"position": 2,
							"value": "Second choice"
						},
						{
							"id": "bf5aaa5c-34bb-4ba6-94f7-a44299565357",
							"position": 3,
							"value": "Third choice"
						}
					]
				},
				{
					"id": "003e4baa-1e52-4c6c-a852-a68a8a5913df",
					"label": "Employee’s Name",
					"name": "cf_employees_name",
					"required": true,
					"position": 4,
					"type": "lookup",
					"field_options": {
						"link": "/lookup_choices",
						"data_source": "5",
						"display_attribute": "name"
					}
				},
				{
					"id": "2a529111-7147-4d82-8065-fc7c75ee3a00",
					"label": "Job Title",
					"name": "cf_job_location",
					"required": true,
					"position": 5,
					"type": "lookup",
					"field_options": {
						"link": "/lookup_choices",
						"data_source": "1"
					}
				},
				{
					"id": "251af3c5-0067-4201-988d-f7fbdbcd3536",
					"label": "VIP",
					"name": "cf_vip",
					"required": true,
					"position": 6,
					"type": "checkbox"
				},
				{
					"id": "c19b6276-70ac-4731-9e96-72ade0e3f6ec",
					"label": "salary",
					"name": "cf_salary",
					"required": true,
					"position": 7,
					"type": "decimal"
				},
				{
					"id": "251af3c5-0067-4201-988d-f7fbdbcd3539",
					"label": "Contact Number",
					"name": "cf_contact_number",
					"required": true,
					"position": 8,
					"type": "number"
				},
				{
					"id": "251af3c5-0067-4201-988d-f7fbdbcd3540",
					"label": "List of Assets",
					"name": "cf_list_of_assets",
					"required": true,
					"position": 9,
					"type": "paragraph"
				}
			]
		}
		return new Response(200, {}, fields);
	});

	server.get('/api/_/tickets/:id/requested_items/:reqId/template-properties', () => {
		let resp = {};

		if (server.usePlaceholderFields) {
			resp = {
				'template_properties': {
					'cf_todays_date': {
						'type': 'date_time',
						'value': 'Mon, 26 Jan, 2026  8:33 PM GMT +0530',
					},
					'cf_bank_name': {
						'type': 'text',
						'value': 'BOA Bank'
					},
					'cf_employee_name': {
						'type': 'dropdown',
						'value': 'First choice',
						'id': 'e7735c48-e9b7-4e17-b3e1-c8582ca000af'
					},
					'cf_employees_name': {
						'type': 'lookup',
						'value': 'Andrea',
						'id': '1',
						'data_source': '5'
					},
					'cf_job_location': {
						'type': 'lookup',
						'value': 'America',
						'id': '5646',
						'data_source': '1'
					},
					'cf_vip': {
						'type': 'checkbox',
						'value': true
					},
					'cf_salary': {
						'type': 'decimal',
						'value': '4567908.20'
					},
					'cf_contact_number': {
						'type': 'number',
						'value': '54546555'
					},
					'cf_list_of_assets': {
						'type': 'paragraph',
						'value': {type: 'table', display_label: 'Assigned assets table data'}
					}
				},
				'document_properties': {
					'name': 'Doc_Generator.docx',
					'attachment_url': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf',
					'attachment_id': 1,
					'id': 1,
					'config': null,
					'pdf_attachment_url': '/api/_/pdf_data'
				}
			}
		} else {
			resp = {
				'template_properties': {
						'{{current.date}}': ['new agenttest1', true],
						'{{bank_address}}': ['test2', true],
						'{{employee.name}}': ['test3', true],
						'{{employee.salary}}': ['test4', true],
						'{{purpose}}': ['test5', true],
						'{{list_of_assets}}': [{type: 'table', display_label: 'Assigned assets table data'}, true]
				},
				'document_properties': {
						'name': 'Doc_Generator.docx',
						'attachment_url': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf',
						'attachment_id': 1,
						'id': 1,
						'config': null,
						'pdf_attachment_url': '/api/_/pdf_data'
				}
			}
		}

		if (server.isEsignConfigured) {
			const sign2SigneeEmail = server.useDuplicateEmail ? 'fs.automation77@gmail.com' : 'fsautomation2@freshservice.com'
			resp.esign_props = [
				{
					'label': 'Sign1',
					'signeeName': 'Name 1',
					'signeeEmail': 'fs.automation77@gmail.com'
				},
				{
					'label': 'Sign2',
					'signeeName': 'Name 2',
					'signeeEmail': sign2SigneeEmail
				}
			];

			resp.document_properties.configs = {
				'signature_info': [
					{
						'x': 77.248,
						'y': 628.2692307692307,
						'id': 1,
						'name': 'Sign1',
						'page': 1,
						'order': 0,
						'width': 108.8,
						'height': 22.846153846153847
					},
					{
						'x': 392.224,
						'y': 249.67582417582415,
						'id': 2,
						'name': 'Sign2',
						'page': 2,
						'order': 1,
						'width': 108.8,
						'height': 22.846153846153847
					}
				]
			};

			if (server.clonedSignature) {
				resp.esign_props.push(resp.esign_props[0]);
				resp.document_properties.configs.signature_info.push({
					...resp.document_properties.configs.signature_info[0],
					'x': 7.248,
					'y': 68.2692307692307,
				});
			}
		}

		return new Response(200, {}, resp);
	});

	server.post('/api/_/tickets/:id/requested_items/:reqId/document-preview', () => {
		if (server.sendPreviewCode) {
			return { preview_code: 'asdf123' };
		}
		return new Response(200, {}, {
			'id': 2,
			'content': 'data:application/vnd.openxmlformats-officedocument.wordprocessingml.document;base64,c2FtcGxlLmRvY3g=',
			'content_updated_at': 1687241474,
			'content_file_name': 'sample.docx',
			'content_file_size': 11,
			'attachmentUrl': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf',
			'content_content_type': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
		});
	});

	server.post('/api/_/tickets/:id/requested_items/:reqId/generate-document', () => {
		return new Response(200, {}, { preview_code: '58bc42f2101a11eeb41cf235d1994f10'})
	});

	server.get('/api/_/tickets/:id/requested_items/:reqId/fetch-draft-document', () => {
		return new Response(200, {}, {
			'id': 3,
			'content_type': 'application/pdf',
			'updated_at': 1687241474,
			'name': 'sample.pdf',
			'size': 11,
			'attachment_url': '/api/_/pdf_data',
			'active_requested_document_id': 123
		});
	});

	server.post('/api/_/tickets/:id/reply-document', () => {

		return new Response(200, {}, {});
	});

	server.get('/api/_/tickets/:ticketId/requested_items/:requestedItemId/fetch-update-preview', () => {

		return new Response(200, {}, {
			'id': 2,
			'content': 'data:application/vnd.openxmlformats-officedocument.wordprocessingml.document;base64,c2FtcGxlLmRvY3g=',
			'content_updated_at': 1687241474,
			'content_file_name': 'sample.docx',
			'content_file_size': 11,
			'attachmentUrl': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf',
			'content_content_type': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
			'active_requested_document_id': 123
		})
	})

	// E-Sign Endpoints

	server.post('/api/_/catalog/requested_items/:reqId/signature-requests', () => {

		return new Response(204, {}, {});
	});

	// Signature-Status endpoint
	const SIGNING_REQUESTS = {
		'signature_requests': [
			{
				'id': 1373,
				'sign_request_id': '7956b9746456fc87eb1602d9cd36d04781f772a3',
				'signature_id': '7ca056da13c1713d5279531c8dd49ad5',
				'email_id': 'fs.automation77@gmail.com',
				'state': 'awaiting_signature',
				'name': 'Name 1',
				'created_at': '2023-10-06T17:30:06+05:30',
				'meta_info': {
						'order': 0,
						'last_viewed_at': null,
						'last_reminded_at': 1696758226
				}
			},
			{
				'id': 1374,
				'sign_request_id': '7956b9746456fc87eb1602d9cd36d04781f772a3',
				'signature_id': '71ee0607acc2075d127d346887feaaaf',
				'email_id': 'fsautomation2@freshservice.com',
				'state': 'awaiting_signature',
				'name': 'Name 2',
				'created_at': '2023-10-06T17:30:06+05:30',
				'meta_info': {
						'order': 1,
						'last_viewed_at': null,
						'last_reminded_at': null
				}
			}
		]
	};

	server.get('/api/_/requested_documents/:activeDocId/signature_requests', () => {
		let signingRequests = JSON.parse(JSON.stringify(SIGNING_REQUESTS));
		switch (true) {
			case server.isDeclined:
				signingRequests.signature_requests[0].state = 'declined';
				signingRequests.signature_requests[0].meta_info.declined_at = 1696758226;
				signingRequests.signature_requests[0].meta_info.decline_reason = 'This is a declined reason';
				return new Response(200, {}, signingRequests);
			case server.isSigned:
				signingRequests.signature_requests[0].state = 'signed';
				signingRequests.signature_requests[0].meta_info.signed_at = 1696758226;
				return new Response(200, {}, signingRequests);
			case server.isFullfilled:
				signingRequests.signature_requests[0].state = 'signed';
				signingRequests.signature_requests[0].meta_info.signed_at = 1696758226;
				signingRequests.signature_requests[1].state = 'signed';
				signingRequests.signature_requests[1].meta_info.signed_at = 1696758226;
				return new Response(200, {}, signingRequests);
			case server.isSignStatusError:
				return new Response(500, {}, {});
			default:
				return new Response(200, {}, signingRequests);
		}
	});

	server.post('/api/_/catalog/requested_items/:reqId/signature-requests/:signReqId/remind', (schema, request) => {
		let signingRequests = JSON.parse(JSON.stringify(SIGNING_REQUESTS));
		const signReqId = request.params.signReqId;
		const signData = signingRequests.signature_requests.find(req => req.id == signReqId);
		signData.meta_info.last_reminded_at = 1696758226;
		if (server.isEmailFailureError) {
			return new Response(400, {}, {});
		}
		return new Response(200, {}, signingRequests);
	});

	server.put('/api/_/requested_documents/:activeDocId/cancel', () => {
		if (server.isCancelSignatureError) {
			return new Response(400, {}, {errors: []});
		}		
		return new Response(200, {}, {});
	})

	server.get('/api/_/document_templates/e_sign_consumption', () => {

		return new Response(200, {}, {'data': {'total_units': 30, 'used_units': 0, 'comsumption_per': 0, 'left_units': 30}})
	});

	server.get('/api/_/document_templates/e_sign_consumption', () => {

		if (server.esignMeteringError) {
			return new Response(400, {}, {errors: []})
		}
		// When the left units are negative we show it as 0
		if (server.isNegativeLeftUnits) {
			return new Response(200, {}, {'data': {'total_units': 30, 'used_units': 0, 'comsumption_per': 0, 'left_units': -3 }})
		}
		return new Response(200, {}, {'data': {'total_units': 30, 'used_units': 0, 'comsumption_per': 0, 'left_units': 30}})
	});
	
	server.get('/api/_/document_templates/fetch_usage_widget', () => {

		if (server.fetchUsageError) {
			return new Response(400, {}, {errors: []})
		}

		return new Response(200, {}, { 
			current_ws_url: 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf',
			all_ws_url: 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf'
		})
	});

	server.get('/api/_/tickets/:ticketId/requested_items/:reqItemId/active-requested-document', () => {
		return {
			id: 1,
			status: server.activeDocumentStatus || 'signature_awaiting',
			esign_app_id: server.activeDocumentEsignAppId || null,
		}
	});

	server.get(`/api/_/ws/:workspace_id/admin/document_templates/:template_id/catalog_items`, async (schema, request) => {
		return {
			catalog_items: [{
				"id": 52,
				"name": "Service Item 3",
				"short_description": "Service Item 3 description",
				"category": "HR Management",
				"display_id": 52,
				"visibility": 1,
				"icon_url": "dummy_icon_url",
			},
			{
				"id": 53,
				"name": "Service Item 4",
				"short_description": "Service Item 4 description",
				"category": "HR Management",
				"display_id": 53,
				"visibility": 2,
				"icon_url": "dummy_icon_url",
			}],
			meta: {
				page: +request.queryParams.page,
				per_page: +request.queryParams.per_page,
				total_entries: server.linkedServiceItemsTotalEntries || 2
			}
		}
	});

	server.get('/api/_/esign_apps', (schema) => {
		if(server.getAppsListFromDb) {
			return {
				esign_apps: schema.db.esignApps
			};
		} else {
			return {
				esign_apps: [{
					"id": "10151",
					"name": "DocuSign - Orch",
					"esign_provider_name": "DocuSign",
					"description": "Perform operations on DocuSign account, users, envelopes and documents.",
					"icon_url": "",
					"installed_app_id": "1014423",
					"esign_enabled": !server.esignAppDisabled,
					"app_enabled": true,
					"show_upgrade": true
				}]
			}
		}
	})

	server.get('/api/_/storage_apps', () => {
		if (server.isStorageAppsApiFailure) {
			return new Response(400, {}, {errors: []});
		}
		const sharepointApp = {
			"id": 697728,
			name: "SharePoint Integration",
			storage_provider_name: "sharepoint_document",
			"description": "Maximize efficiency by seamlessly managing files and permissions in Microsoft SharePoint.",
			"icon_url": "",
			"site_url": "https://yourdomain.sharepoint.com/",
			"installed_app_id": server.storageAppsNotInstalled ? null : 1014423,
			"app_enabled": !server.disableStorageApp
		};
		const googleDriveApp = {
			"id": 697729,
			name: "Google Drive",
			storage_provider_name: "gdrive_document",
			"description": "Store and manage documents in Google Drive.",
			"icon_url": "",
			"site_url": "",
			"installed_app_id": server.storageAppsWithGdriveNotInstalled ? null : 1014424,
			"app_enabled": !server.disableStorageApp
		};
		if (server.storageAppIsGdrive) {
			return {
				storage_apps: [{
					...googleDriveApp,
					"id": 697728,
					"installed_app_id": server.storageAppsNotInstalled ? null : 1014424
				}]
			};
		}
		if (server.storageAppsWithGdriveNotInstalled) {
			return {
				storage_apps: [sharepointApp, googleDriveApp]
			};
		}
		if (server.storageAppsBothInstalled) {
			return {
				storage_apps: [
					{
						...sharepointApp,
						installed_app_id: 1014423
					},
					{
						...googleDriveApp,
						installed_app_id: 1014424
					}
				]
			};
		}
		return {
			storage_apps: [sharepointApp]
		};
	});

	server.patch('/api/_/workspaces/:workspace_id/esign_settings', ()=>{
		if (server.isWsEsignProviderSaveError) {
			return new Response(400, {}, {errors: []});
		} else if (server.isWsEsignProviderDisabledError) {
			return new Response(400, {}, {error: 'invalid_or_disabled_esign_provider'});
		}
		return new Response(200, {}, {});
	});

	server.get('/api/_/workspaces/:workspace_id/esign_settings', () => {
		if(server.isWsEsignProviderGetError) {
			return new Response(400, {}, {errors: []});
		}
		return {
			esign_app_id: 0
		}
	});

	server.get('/api/_/tickets/:ticket_id/document_fulfillment_settings', () => {
		const ids = [1,22567,10];
		return { 
			service_items: ids.map(id => ({
				id,
				document_fulfillment_settings: {
					restricted_document: false,
					esign_document: false,
					resolved_esign_app_id: id === 10 ? 10151 : 0,
				}
			}))
		}
	});

	server.get('/api/_/pdf_data', () => {
		return new Response(
			200,
			{ 'Content-Type': 'application/json' },
			JSON.stringify({ data: atob(base64Pdf) })
		);
	});

	// Mock API for getPdfAttachment service method
	server.post('/api/_/ws/:workspace_id/admin/document_templates/preview', () => {
		
		if (server.pdfGenerationError) {
			return new Response(400, {}, { errors: ['PDF generation failed'] });
		}
		
		server.pdfGenerationStarted = true;

		return new Response(202, {}, { status: 'started' });
	});

	server.get('/api/_/ws/:workspace_id/admin/document_templates/preview_progress', () => {
		// Init or polling increment
		server.pdfPollCount = (server.pdfPollCount || 0) + 1;
		
		if (server.pdfProgressError) {
			return new Response(500, {}, { errors: [{ message: 'Progress check failed', status: 500 }] });
		}
		
		if (server.pdfGenerationTimeout) {
			return new Response(200, {}, { 
				status: 'pending'
			});
		}

		if(server.pdfGenerationFailed) {
			return new Response(200, {}, { 
				status: 'failed'
			});
		}

		if (server.pdfPollCount >= 3 || server.pdfGenerationReady) {
			// Simulate PDF generation completion
					return new Response(200, {}, { 
						status: 'ready',
						pdf_attachment: {
							id: 1000,
							name: `generated_pdf.pdf`,
							attachment_url: '/api/_/pdf_data',
							content_type: 'application/pdf',
							size: 245760,
							created_at: new Date().toISOString()
						}
					});
		} else {
			// Simulate PDF generation in progress
			return new Response(200, {}, { 
				status: 'pending'
			});
		}
	});

	server.get('/api/_/ws/:workspace_id/admin/document_templates/storage-app-placeholder', () => {
		return [
			{
				name: 'requester',
				type: 'module',
				placeholders: [
					{
						name: 'basic.information',
						label: 'Basic Information',
						type: 'group',
						placeholders: [
							{
								name: 'requester.firstname',
								label: 'First Name',
								value: '{{ticket.requester.firstname}}',
							},
							{
								name: 'requester.lastname',
								label: 'Last Name',
								value: '{{ticket.requester.lastname}}',
							},
							{
								name: 'requester.job_title',
								label: 'Title',
								value: '{{ticket.requester.job_title}}',
							},
							{
								name: 'requester.email',
								label: 'Email',
								value: '{{ticket.requester.email}}',
							},
							{
								name: 'requester.name',
								label: 'Name',
								value: '{{ticket.requester.name}}',
							},
							{
								name: 'requester.reporting_manager',
								label: 'Reporting Manager',
								value: '{{ticket.requester.reporting_manager}}',
								placeholders: [
									{
										name: 'requester.reporting_manager.email',
										label: 'Reporting Manager Email',
										value: '{{ticket.requester.reporting_manager.email}}',
									}
								]
							},
							{
								name: 'requester.custom_line',
								label: 'Custom single-line',
								value: '{{ticket.requester.custom_line}}',
							},
							{
								name: 'requester.custom_number',
								label: 'Custom number',
								value: '{{ticket.requester.custom_number}}',
							}
						]
					}
				]
			},
			{
				name: 'requested_for',
				type: 'module',
				placeholders: [
					{
						name: 'basic.information',
						label: 'Basic Information',
						type: 'group',
						placeholders: [
							{
								name: 'requested_for.firstname',
								label: 'Requested For First Name',
								value: '{{requested_for.firstname}}',
							},
							{
								name: 'requested_for.lastname',
								label: 'Requested For Last Name',
								value: '{{requested_for.lastname}}',
							}
						]
					},
					{
						name: 'additional.information',
						label: 'Additional Information',
						type: 'group',
						placeholders: [
							{
								name: 'requested_for.email',
								label: 'Requested For Email',
								value: '{{requested_for.email}}',
							},
							{
								name: 'requested_for.phone',
								label: 'Requested For Phone',
								value: '{{requested_for.phone}}',
							}
						]
					}
				]
			}
		]
	});
}

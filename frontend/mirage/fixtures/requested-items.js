import {
	RTE_LARGE_CONTENT_WITH_LINKS,
	RTE_USAGE_GUIDELINES,
	RTE_ADDITIONAL_NOTES,
	RTE_SIMPLE_CONTENT_4,
	RTE_SIMPLE_CONTENT_5
} from './rte-content-constants';
import { CHECKLIST_STATUS } from 'freshservice/constants/service-requests/common';

export default [
	{
		id: 1,
		name: "Zoom Pro",
		cost: "100.00",
		service_request_id: 12,
		ticket_id: 12,
		from_date: null,
		fulfilled: false,
		fulfilled_quantity: 0,
		item_id: 1,
		checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
		checklist_id: 'cl-normal',
		item: {
			id: 10,
			application_id: null,
			ci_type_id: null,
			cost_visibility: true,
			quantity_visibility: true,
			deleted: false,
			name: "Zoom Pro",
			display_id: 1,
			ci_type: {
				id :	25,
				name:	"laptop_1",
				label:	"Laptop"
			},
			product_id: null,
			icon_detail: {
				name: "zoom-pro-new.png",
				type: "image/png"
			},
			item_type: {
				id: 1,
				name: "permanent"
			},
			product: {},
			custom_fields: []
		},
		location: null,
		parent: true,
		quantity: 1,
		remarks: null,
		stage: {
			id: 1,
			name: "Requested"
		},
		to_date: null,
		custom_fields: {}
	},
	{
		id: 2,
		name: "Zoom Pro 2",
		cost: "200.00",
		service_request_id: 12,
		ticket_id: 12,
		from_date: null,
		fulfilled: true,
		fulfilled_quantity: 1,
		item_id: 2,
		parent: false,
		checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
		checklist_id: 'cl-fulfilled',
		item: {
			id: 10,
			application_id: null,
			ci_type_id: null,
			cost_visibility: true,
			quantity_visibility: true,
			deleted: false,
			name: "Zoom Pro",
			product_id: null,
			display_id: 2,
			ci_type: {
				id :	25,
				name:	"Computer_1",
				label:	"Computer"
			},
			icon_detail: {
				name: "zoom-pro-new.png",
				type: "image/png"
			},
			item_type: {
				id: 1,
				name: "permanent"
			},
			product: {},
			custom_fields: []
		},
		location: null,
		quantity: 1,
		remarks: null,
		stage: {
			id: 4,
			name: "Fulfilled"
		},
		to_date: null,
		custom_fields: {}
	},
	{
		id: 3,
		item_id: 3,
		from_date: "2021-11-25T00:00:00+05:30",
		to_date: "2021-11-30T00:00:00+05:30",
		checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
		checklist_id: 'cl-error',
		location: {
			id: 5,
			name: "Canada"
		},
		quantity: 1,
		service_request_id: 12,
		ticket_id: 12,
		remarks: null,
		stage: {
			id: 1,
			name: "Requested"
		},
		fulfilled: false,
		fulfilled_quantity: 0,
		cost: "699.00",
		parent: false,
		item: {
			name: "Loaner Adobe Photoshop CS6",
			display_id: 3,
			product_id: null,
			deleted: false,
			item_type: {
				id: 2,
				name: "LOANER"
			},
			ci_type_id: 2,
			cost_visibility: true,
			quantity_visibility: true,
			icon_detail: {
				name: "photoshop-new.png",
				type: "image/png",
				url: "http://localhost.freshservice-dev.com:3000/assets/cdn-ignored/sprites/service-catalog/photoshop-new.png"
			},
			application_id: null,
			short_description: "Loaner Adobe Photoshop CS6 SI with custom fields short description",
			description: "<p>Loaner Adobe Photoshop CS6 SI with custom fields longer description</p>\n",
			custom_fields: [
				{
					created_at: "2021-12-17T05:51:37+05:30",
					deleted: false,
					description: null,
					id: "149f4d8c-029c-476d-9c2d-00af9c02e9de",
					label: "Custom Text",
					name: "custom_text",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						placeholder: "Custom Text"
					},
					visible_in_portal: true,
					field_type: "custom_text",
					item_id: 3,
					position: 1,
					required: false,
					choices: [],
					nested_fields: []
				},
				{
					created_at: "2021-12-17T05:51:37+05:30",
					deleted: false,
					description: null,
					id: "dbe9a6a9-5b2a-4787-b95f-1b21c24b225b",
					label: "Custom Para",
					name: "custom_para",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						placeholder: "Custom Para"
					},
					visible_in_portal: true,
					field_type: "custom_paragraph",
					item_id: 3,
					position: 2,
					required: true,
					choices: [],
					nested_fields: []
				},
				{
					created_at: "2021-12-17T05:51:37+05:30",
					deleted: false,
					description: null,
					id: "a747a7d1-f026-4769-b47c-89abe9496080",
					label: "Custom Checkbox",
					name: "custom_checkbox",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						placeholder: ""
				},
					visible_in_portal: true,
					field_type: "custom_checkbox",
					item_id: 3,
					position: 3,
					required: true,
					choices: [],
					nested_fields: []
				},
				{
					created_at: "2021-12-17T05:51:37+05:30",
					deleted: false,
					description: null,
					id: "7a47896c-7514-4a28-bb97-882dc192302c",
					label: "Custom Number",
					name: "custom_number",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						placeholder: "Custom Number"
					},
					visible_in_portal: true,
					field_type: "custom_number",
					item_id: 3,
					position: 4,
					required: true,
					choices: [],
					nested_fields: []
				},
				{
					created_at: "2021-12-17T05:51:37+05:30",
					deleted: false,
					description: null,
					id: "8027c993-4c30-4efd-b453-9c69dab96afa",
					label: "custom date",
					name: "custom_date",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "custom_date",
					item_id: 3,
					position: 5,
					required: false,
					choices: [],
					nested_fields: []
				},
			{
					created_at: "2021-12-17T05:51:37+05:30",
					deleted: false,
					description: null,
					id: "978b9558-2cfb-4b1d-8cd1-6180807656e1",
					label: "Custom DD",
					name: "custom_dd",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "custom_dropdown",
					item_id: 3,
					position: 6,
					required: false,
					choices: [
						[
							"First Choice",
							"Second Choice"
						]
					],
					nested_fields: []
				},
				{
					created_at: "2021-12-17T05:51:37+05:30",
					deleted: false,
					description: null,
					id: "2db76867-a7a5-42bf-8c5a-d6bd901f4dd6",
					label: "custom decimal",
					name: "custom_decimal",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "custom_decimal",
					item_id: 3,
					position: 7,
					required: false,
					choices: [],
					nested_fields: []
				},
				{
					created_at: "2021-12-17T05:51:37+05:30",
					deleted: false,
					description: null,
					id: "e8e3413a-e6d5-451a-8b41-f60b7064749d",
					label: "custom multi dd",
					name: "custom_multi_dd",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						required_for_create: "false",
						visible_in_public: "false",
						required_for_closure: "false",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "custom_multi_select_dropdown",
					item_id: 3,
					position: 8,
					required: false,
					choices: [
						[
							"sdsdsd",
							"ded73598-fcdd-4772-8f86-05b5cdf36f9e"
						],
						[
							"second choce",
							"ef01a50d-4e9a-41ab-b112-3cc231ff40e4"
						],
						[
							"First Choice",
							"23d30372-1ed5-4e9f-988e-dd8281ca2ca7"
						]
					],
					nested_fields: []
				},
				{
					created_at: "2021-12-17T05:51:37+05:30",
					deleted: false,
					description: null,
					id: "f6e4cc61-2b87-47a0-93af-73c67d88bab9",
					label: "dependent field",
					name: "dependent_field",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						required_for_create: "false",
						visible_in_public: "false",
						required_for_closure: "false",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "nested_field",
					item_id: 3,
					position: 9,
					required: false,
					choices: [],
					nested_fields: [
						{
							created_at: "2021-12-17T05:51:37+05:30",
							deleted: false,
							description: null,
							id: "b2b17f24-fca0-4759-98c6-bad62a406533",
							label: "dependent field 2",
							name: "dependent_field_2",
							updated_at: "2022-01-07T07:16:54+05:30",
							item_field_id: "f6e4cc61-2b87-47a0-93af-73c67d88bab9",
							level: 2
						},
						{
							created_at: "2021-12-17T05:51:37+05:30",
							deleted: false,
							description: null,
							id: "bd550c3b-993c-43d4-bfdb-dbb7af7005ab",
							label: "dependent field 3",
							name: "dependent_field_3",
							updated_at: "2022-01-07T07:16:54+05:30",
							item_field_id: "f6e4cc61-2b87-47a0-93af-73c67d88bab9",
							level: 3
						}
					],
					nested_field_choices: [
						[
							"category 1",
							"category 1",
							[
								[
									"subcategory 1",
									"subcategory 1",
									[
										[
											"item 1",
											"item 1"
										],
										[
											"item 2",
											"item 2"
										]
									]
								],
								[
									"subcategory 2",
									"subcategory 2",
									[
										[
											"item 1",
											"item 1"
										],
										[
											"item 2",
											"item 2"
										]
									]
								],
								[
									"subcategory 3",
									"subcategory 3",
									[
										[
											"item 4",
											"item 4"
										],
										[
											"item 8",
											"item 8"
										]
									]
								]
							]
						],
						[
							"category 2",
							"category 2",
							[
								[
									"subcategory 1",
									"subcategory 1",
									[
										[
											"item 1",
											"item 1"
										],
										[
											"item 2",
											"item 2"
										]
									]
								]
							]
						]
					]
				},
				{
					created_at: "2021-12-17T05:51:37+05:30",
					deleted: false,
					description: null,
					id: "64830911-969b-486b-9c52-ff3e06401b0d",
					label: "custom url",
					name: "custom_url",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "custom_url",
					item_id: 3,
					position: 10,
					required: false,
					choices: [],
					nested_fields: []
				},
				{
					created_at: "2021-12-17T05:51:37+05:30",
					deleted: false,
					description: null,
					id: "69c21c45-45c3-4fce-a49c-ec10b6a4a7d0",
					label: "custom contentcustom content",
					name: "custom_content",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						content_name: "custom content",
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "custom_static_rich_text",
					item_id: 3,
					position: 11,
					required: false,
					choices: [],
					nested_fields: []
				},
				{
					created_at: "2021-12-28T07:57:13+05:30",
					deleted: false,
					description: null,
					id: "da038d5a-f16f-4348-90b5-06c672602508",
					label: "custom location",
					name: "custom_location",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						required_for_create: "false",
						link: "/lookup_choices",
						visible_in_public: "false",
						required_for_closure: "false",
						conditions: "[]",
						data_source: "1",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "custom_lookup_bigint",
					item_id: 3,
					position: 12,
					required: false,
					choices: [],
					nested_fields: []
				},
				{
					created_at: "2022-01-07T07:16:54+05:30",
					deleted: false,
					description: null,
					id: "86863768-f7c4-4288-8a4b-c8ed94b5863e",
					label: "custom multi dropdown",
					name: "custom_lookup_multi_dropdown",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						required_for_create: "false",
						link: "/lookup_choices",
						visible_in_public: "false",
						required_for_closure: "false",
						conditions: "[]",
						data_source: "1",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "custom_multi_lookup",
					item_id: 3,
					position: 13,
					required: false,
					choices: [],
					nested_fields: []
				},
				{
					created_at: "2022-01-07T07:16:54+05:30",
					deleted: false,
					description: null,
					id: "rte-field-1",
					label: "Project Description",
					name: "custom_rich_text_1",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "custom_rich_text",
					item_id: 3,
					position: 14,
					required: false,
					choices: [],
					nested_fields: []
				},
				{
					created_at: "2022-01-07T07:16:54+05:30",
					deleted: false,
					description: null,
					id: "rte-field-2",
					label: "Usage Guidelines",
					name: "custom_rich_text_2",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "custom_rich_text",
					item_id: 3,
					position: 15,
					required: false,
					choices: [],
					nested_fields: []
				},
				{
					created_at: "2022-01-07T07:16:54+05:30",
					deleted: false,
					description: null,
					id: "rte-field-3",
					label: "Additional Notes",
					name: "custom_rich_text_3",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "custom_rich_text",
					item_id: 3,
					position: 16,
					required: false,
					choices: [],
					nested_fields: []
				},
				{
					created_at: "2022-01-07T07:16:54+05:30",
					deleted: false,
					description: null,
					id: "rte-field-4",
					label: "RTE Field 4",
					name: "custom_rich_text_4",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "custom_rich_text",
					item_id: 3,
					position: 17,
					required: false,
					choices: [],
					nested_fields: []
				},
				{
					created_at: "2022-01-07T07:16:54+05:30",
					deleted: false,
					description: null,
					id: "rte-field-5",
					label: "RTE Field 5",
					name: "custom_rich_text_5",
					updated_at: "2022-01-07T07:16:54+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "custom_rich_text",
					item_id: 3,
					position: 18,
					required: false,
					choices: [],
					nested_fields: []
				}				
			]
		},
		custom_fields: {
			custom_text: "random textrandom textrandom textrandom textrandom textrandom textrandom textrandom textrandom textrandom textrandom textrandom textrandom textrandom textrandom text",
			custom_para: "custom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraphcustom paragraph",
			custom_checkbox: true,
			custom_number: 2334455656,
			custom_date: "2021-12-31T11:00:00+05:30",
			custom_dd: "First Choice",
			custom_decimal: "12.3",
			custom_multi_dd: [
				"sdsdsd",
				"second choce",
				"First Choice"
			],
			dependent_field: "category 1",
			dependent_field_2: "subcategory 3",
			dependent_field_3: "item 4",
			custom_url: "https://google.com",
			custom_location: {
				id: 6,
				name: "US"
			},
			custom_lookup_multi_dropdown: [
				{
					id: 5,
					name: "Canada"
				},
				{
					id: 11,
					name: "India"
				}
			],
		custom_rich_text_1: RTE_LARGE_CONTENT_WITH_LINKS,
		custom_rich_text_2: RTE_USAGE_GUIDELINES,
		custom_rich_text_3: RTE_ADDITIONAL_NOTES,
		custom_rich_text_4: RTE_SIMPLE_CONTENT_4,
		custom_rich_text_5: RTE_SIMPLE_CONTENT_5,
		},
	},
	{
		id: 4,
		name: "Zoom Pro",
		cost: "100.00",
		service_request_id: 30,
		from_date: null,
		fulfilled: false,
		item_id: 1,
		item: {
			id: 10,
			application_id: null,
			ci_type_id: null,
			cost_visibility: true,
			quantity_visibility: true,
			deleted: false,
			name: "Zoom Pro",
			display_id: 1,
			ci_type: {
				id :	25,
				name:	"laptop_1",
				label:	"Laptop"
			},
			product_id: null,
			icon_detail: {
				name: "zoom-pro-new.png",
				type: "image/png"
			},
			item_type: {
				id: 1,
				name: "permanent"
			},
			product: {}
		},
		location: null,
		parent: true,
		quantity: 1,
		remarks: null,
		stage: {
			id: 1,
			name: "Requested"
		},
		to_date: null
	},
	{
		id: 5,
		name: "Zoom Pro",
		cost: "100.00",
		service_request_id: 31,
		from_date: null,
		fulfilled: false,
		item_id: 1,
		item: {
			id: 10,
			application_id: null,
			ci_type_id: null,
			cost_visibility: true,
			quantity_visibility: true,
			deleted: false,
			name: "Zoom Pro",
			display_id: 1,
			ci_type: {
				id :	25,
				name:	"laptop_1",
				label:	"Laptop"
			},
			product_id: null,
			icon_detail: {
				name: "zoom-pro-new.png",
				type: "image/png"
			},
			item_type: {
				id: 1,
				name: "permanent"
			},
			product: {}
		},
		location: null,
		parent: true,
		quantity: 1,
		remarks: null,
		stage: {
			id: 1,
			name: "Requested"
		},
		to_date: null
	},
	{
		id: 6,
		name: "Zoom Pro",
		cost: "100.00",
		service_request_id: 32,
		from_date: null,
		fulfilled: false,
		item_id: 1,
		item: {
			id: 10,
			application_id: null,
			ci_type_id: null,
			cost_visibility: true,
			quantity_visibility: true,
			deleted: false,
			name: "Zoom Pro",
			display_id: 1,
			ci_type: {
				id :	25,
				name:	"laptop_1",
				label:	"Laptop"
			},
			product_id: null,
			icon_detail: {
				name: "zoom-pro-new.png",
				type: "image/png"
			},
			item_type: {
				id: 1,
				name: "permanent"
			},
			product: {}
		},
		location: null,
		parent: true,
		quantity: 1,
		remarks: null,
		stage: {
			id: 1,
			name: "Requested"
		},
		to_date: null
	},
	{
		id: 7,
		name: "Zoom Pro",
		cost: "100.00",
		service_request_id: 33,
		from_date: null,
		fulfilled: false,
		item_id: 1,
		item: {
			id: 10,
			application_id: null,
			ci_type_id: null,
			cost_visibility: true,
			quantity_visibility: true,
			deleted: false,
			name: "Zoom Pro",
			display_id: 1,
			ci_type: {
				id :	25,
				name:	"laptop_1",
				label:	"Laptop"
			},
			product_id: null,
			icon_detail: {
				name: "zoom-pro-new.png",
				type: "image/png"
			},
			item_type: {
				id: 1,
				name: "permanent"
			},
			product: {}
		},
		location: null,
		parent: true,
		quantity: 1,
		remarks: null,
		stage: {
			id: 1,
			name: "Requested"
		},
		to_date: null
	},
	{
		id: 8,
		name: "Zoom Pro",
		cost: "100.00",
		service_request_id: 34,
		from_date: null,
		fulfilled: false,
		item_id: 1,
		item: {
			id: 10,
			application_id: null,
			ci_type_id: null,
			cost_visibility: true,
			quantity_visibility: true,
			deleted: false,
			name: "Zoom Pro",
			display_id: 1,
			ci_type: {
				id :	25,
				name:	"laptop_1",
				label:	"Laptop"
			},
			product_id: null,
			icon_detail: {
				name: "zoom-pro-new.png",
				type: "image/png"
			},
			item_type: {
				id: 1,
				name: "permanent"
			},
			product: {}
		},
		location: null,
		parent: true,
		quantity: 1,
		remarks: null,
		stage: {
			id: 1,
			name: "Requested"
		},
		to_date: null
	},
	{
		id: 9,
		name: "Zoom Pro",
		cost: "100.00",
		service_request_id: 35,
		from_date: null,
		fulfilled: false,
		item_id: 1,
		item: {
			id: 10,
			application_id: null,
			ci_type_id: null,
			cost_visibility: true,
			quantity_visibility: true,
			deleted: false,
			name: "Zoom Pro",
			display_id: 1,
			ci_type: {
				id :	25,
				name:	"laptop_1",
				label:	"Laptop"
			},
			product_id: null,
			icon_detail: {
				name: "zoom-pro-new.png",
				type: "image/png"
			},
			item_type: {
				id: 1,
				name: "permanent"
			},
			product: {}
		},
		location: null,
		parent: true,
		quantity: 1,
		remarks: null,
		stage: {
			id: 1,
			name: "Requested"
		},
		to_date: null
	},
	{
		id: 10,
		name: "Loaned Req Item Zoom Pro",
		cost: "100.00",
		service_request_id: 36,
		from_date: null,
		fulfilled: false,
		item_id: 1,
		item: {
			id: 10,
			application_id: null,
			ci_type_id: null,
			cost_visibility: true,
			quantity_visibility: true,
			deleted: false,
			name: "Zoom Pro",
			display_id: 1,
			ci_type: {
				id :	25,
				name:	"laptop_1",
				label:	"Laptop"
			},
			product_id: null,
			icon_detail: {
				name: "zoom-pro-new.png",
				type: "image/png"
			},
			item_type: {
				id: 2,
				name: "loaner"
			},
			product: {}
		},
		location: null,
		parent: true,
		quantity: 1,
		remarks: null,
		stage: {
			id: 1,
			name: "Requested"
		},
		to_date: null
	},
	{
		id: 11,
		from_date: null,
		to_date: null,
		item_id: 516,
		location: null,
		quantity: 1,
		service_request_id: 13,
		remarks: null,
		is_parent: true,
		fulfilled_quantity: 0,
		stage: {
				id: 1,
				name: 'Requested'
		},
		fulfilled: false,
		cost: null,
		ticket_id: 13,
		document_fulfilled: false,
		item: {
				id: 22567,
				name: 'Doc testing',
				display_id: 516,
				deleted: false,
				item_type: {
						id: 102,
						name: 'document'
				},
				workspace_id: 2,
				cost_visibility: false,
				quantity_visibility: false,
				icon_detail: {
						name: 'services-default.png',
						type: 'image/png',
						url: ''
				},
				ci_type: {},
				product: {}
		}
	},
	{
		id: 12,
		from_date: null,
		to_date: null,
		item_id: 517,
		ticket_id: 343,
		service_request_id: 343,
		location: null,
		quantity: 1,
		stage: {
			id: 1,
			name: "Requested"
		},
		custom_fields: {
			category: "category 1",
			cd_02_subcategory: null,
			cd_01_item: null,
			dynamic_dropdown: "First Choice",
			section_text: "dummy text"
		},
		item: {
			name: "Adobe indesign",
			display_id: 3,
			product: {},
			deleted: false,
			item_type: {
				id: 1,
				name: "permanent"
			},
			ci_type: {},
			cost_visibility: true,
			quantity_visibility: true,
			attachment_mandatory: false,
			icon_detail: {
				name: "photoshop-new.png",
				type: "image/png",
				url: "http://localhost.freshservice-dev.com:3000/assets/cdn-ignored/sprites/service-catalog/photoshop-new.png"
			},
			application_id: null,
			short_description: "LAdobe indesign SI with custom fields short description",
			description: "<p>Adobe indesign SI with custom fields longer description</p>\n",
			custom_fields: [
				{
					created_at: "2024-05-06T07:23:49+05:30",
					deleted: false,
					description: null,
					id: "72dbcc10-df78-4075-a5bc-f97d293a7606",
					label: "category",
					name: "category",
					updated_at: "2024-05-06T07:23:49+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						im_api_name: "software_installation::adobe_indesign::cf_category",
						required_for_create: "false",
						requester_can_edit: "true",
						visible_in_public: "false",
						required_for_closure: "false",
						displayed_to_requester: "true",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "nested_field",
					item_id: 517,
					position: 1,
					required: false,
					choices: [],
					nested_fields: [
						{
							created_at: "2024-05-06T07:23:49+05:30",
							deleted: false,
							description: null,
							id: "089efd8d-fbc1-439c-b7b3-09d02d041dfe",
							label: "subcategory",
							name: "cd_02_subcategory",
							updated_at: "2024-05-06T07:23:49+05:30",
							item_field_id: "72dbcc10-df78-4075-a5bc-f97d293a7606",
							level: 2
						},
						{
							created_at: "2024-05-06T07:23:49+05:30",
							deleted: false,
							description: null,
							id: "63510a3a-a69f-4ea5-a555-6e2b2df58a0f",
							label: "item",
							name: "cd_01_item",
							updated_at: "2024-05-06T07:23:49+05:30",
							item_field_id: "72dbcc10-df78-4075-a5bc-f97d293a7606",
							level: 3
						}
					],
					nested_field_choices: [
						[
							"category 1",
							"category 1",
							[
								[
									"subcategory 1",
									"subcategory 1",
									[
										[
											"item 1",
											"item 1"
										],
										[
											"item 2",
											"item 2"
										]
									]
								],
								[
									"subcategory 2",
									"subcategory 2",
									[
										[
											"item 1",
											"item 1"
										],
										[
											"item 2",
											"item 2"
										]
									]
								],
								[
									"subcategory 3",
									"subcategory 3",
									[]
								]
							]
						],
						[
							"category 2",
							"category 2",
							[
								[
									"subcategory 1",
									"subcategory 1",
									[
										[
											"item 1",
											"item 1"
										],
										[
											"item 2",
											"item 2"
										]
									]
								]
							]
						]
					]
				},
				{
					created_at: "2024-05-06T07:23:49+05:30",
					deleted: false,
					description: null,
					id: "8d99091a-3077-4436-b247-580571745532",
					label: "dynamic dropdown",
					name: "dynamic_dropdown",
					updated_at: "2024-05-06T07:23:49+05:30",
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						im_api_name: "software_installation::adobe_indesign::cf_dynamic_dropdown",
						required_for_create: "false",
						requester_can_edit: "true",
						visible_in_public: "false",
						required_for_closure: "false",
						section_info: "[{\"sectionFields\":[\"v4CVr0FRK7FIuI0pAI3Ja3eDzCShSRWP\"],\"sectionChoices\":[\"First Choice\"]}]",
						isSection: "true",
						displayed_to_requester: "true",
						placeholder: ""
					},
					visible_in_portal: true,
					field_type: "custom_dropdown",
					item_id: 517,
					position: 2,
					required: false,
					choices: [
						[
							"First Choice",
							"First Choice"
						],
						[
							"Second Choice",
							"Second Choice"
						]
					],
					nested_fields: [],
					sections: [
						{
							name: "First Choice",
							fields: [
								{
									created_at: "2024-05-06T07:23:49+05:30",
									deleted: false,
									description: null,
									id: "v4CVr0FRK7FIuI0pAI3Ja3eDzCShSRWP",
									label: "section text",
									name: "section_text",
									updated_at: "2024-05-06T07:23:49+05:30",
									field_options: {
										visible_in_agent_portal: "true",
										pdf: "true",
										im_api_name: "software_installation::adobe_indesign::cf_section_text",
										required_for_create: "false",
										requester_can_edit: "true",
										visible_in_public: "false",
										required_for_closure: "false",
										displayed_to_requester: "true",
										placeholder: ""
									},
									visible_in_portal: true,
									field_type: "custom_text",
									item_id: 517,
									position: 1,
									required: false,
									choices: [],
									nested_fields: []
								}
							]
						}
					]
				}
			]
		}
	},
	// Requested item with Formula Fields for integration testing (Parent item)
	{
		id: 13,
		item_id: 100,
		from_date: null,
		to_date: null,
		location: null,
		quantity: 1,
		service_request_id: 12,
		ticket_id: 12,
		remarks: null,
		is_parent: true,
		checklist_status: CHECKLIST_STATUS.PENDING,
		stage: {
			id: 1,
			name: "Requested"
		},
		fulfilled: false,
		fulfilled_quantity: 0,
		cost: "150.00",
		document_fulfilled: false,
		item: {
			id: 100,
			name: "Formula Field Test Item",
			display_id: 100,
			product_id: null,
			deleted: false,
			item_type: {
				id: 1,
				name: "permanent"
			},
			ci_type_id: 25,
			ci_type: {
				id: 25,
				name: "laptop_1",
				label: "Laptop"
			},
			product: {},
			cost_visibility: true,
			quantity_visibility: true,
			icon_detail: {
				name: "services-default.png",
				type: "image/png"
			},
			application_id: null,
			short_description: "Service item with formula fields for testing",
			description: "<p>This service item contains various formula field types for integration testing.</p>",
			custom_fields: [
				// Input field - Unit Price (Decimal)
				{
					id: "input-unit-price",
					label: "Unit Price",
					name: "unit_price",
					field_type: "custom_decimal",
					type: 1010,
					item_id: 100,
					position: 1,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false"
					},
					choices: [],
					nested_fields: []
				},
				// Input field - Quantity (Number)
				{
					id: "input-quantity",
					label: "Quantity",
					name: "item_quantity",
					field_type: "custom_number",
					type: 1004,
					item_id: 100,
					position: 2,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false"
					},
					choices: [],
					nested_fields: []
				},
				// Formula field - Number output (Total Cost = Unit Price * Quantity)
				{
					id: "formula-total-cost",
					label: "Total Cost",
					name: "formula_total_cost",
					field_type: "custom_number",
					type: 1004,
					item_id: 100,
					position: 3,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true",
						expression_details: {
							ui_expr: "({{unit_price}}*{{item_quantity}})",
							form_fields: ["unit_price", "item_quantity"]
						}
					},
					choices: [],
					nested_fields: []
				},
				// Input field - Text (First Name)
				{
					id: "input-first-name",
					label: "First Name",
					name: "first_name",
					field_type: "custom_text",
					type: 1001,
					item_id: 100,
					position: 4,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false"
					},
					choices: [],
					nested_fields: []
				},
				// Input field - Text (Last Name)
				{
					id: "input-last-name",
					label: "Last Name",
					name: "last_name",
					field_type: "custom_text",
					type: 1001,
					item_id: 100,
					position: 5,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false"
					},
					choices: [],
					nested_fields: []
				},
				// Formula field - Text output (Full Name = First + Last)
				{
					id: "formula-full-name",
					label: "Full Name",
					name: "formula_full_name",
					field_type: "custom_text",
					type: 1001,
					item_id: 100,
					position: 6,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true",
						expression_details: {
							ui_expr: "concat({{first_name}}, {{last_name}})",
							form_fields: ["first_name", "last_name"]
						}
					},
					choices: [],
					nested_fields: []
				},
				// Formula field - Boolean output (Is High Value = Total Cost > 100)
				{
					id: "formula-is-high-value",
					label: "Is High Value Order",
					name: "formula_is_high_value",
					field_type: "custom_checkbox",
					type: 1006,
					item_id: 100,
					position: 7,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true",
						expression_details: {
							ui_expr: "({{unit_price}}*{{item_quantity}})>100",
							form_fields: ["unit_price", "item_quantity"]
						}
					},
					choices: [],
					nested_fields: []
				},
				// Formula field - Decimal output (Discounted Price = Total Cost * 0.9)
				{
					id: "formula-discounted-price",
					label: "Discounted Price",
					name: "formula_discounted_price",
					field_type: "custom_decimal",
					type: 1010,
					item_id: 100,
					position: 8,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true",
						expression_details: {
							ui_expr: "({{unit_price}}*{{item_quantity}})*0.9",
							form_fields: ["unit_price", "item_quantity"]
						}
					},
					choices: [],
					nested_fields: []
				},
				// Formula field - Date output (Delivery Date = Order Date + 30 days)
				{
					id: "formula-delivery-date",
					label: "Expected Delivery Date",
					name: "formula_delivery_date",
					field_type: "custom_date",
					type: 1018,
					item_id: 100,
					position: 9,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true",
						date_only: true,
						expression_details: {
							ui_expr: "addDays('2024-12-04', 30)",
							form_fields: []
						}
					},
					choices: [],
					nested_fields: []
				},
				// Formula field - DateTime output (Processing DateTime)
				{
					id: "formula-processing-datetime",
					label: "Processing DateTime",
					name: "formula_processing_datetime",
					field_type: "custom_date_time",
					type: 1007,
					item_id: 100,
					position: 10,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true",
						expression_details: {
							ui_expr: "addHours('2024-12-04T10:00:00', 48)",
							form_fields: []
						}
					},
					choices: [],
					nested_fields: []
				},
				// Input field - Text with special characters
				{
					id: "input-special-notes",
					label: "Special Notes",
					name: "special_notes",
					field_type: "custom_text",
					type: 1001,
					item_id: 100,
					position: 11,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false"
					},
					choices: [],
					nested_fields: []
				},
				// Formula field - Based on special character input
				{
					id: "formula-formatted-notes",
					label: "Formatted Notes",
					name: "formula_formatted_notes",
					field_type: "custom_text",
					type: 1001,
					item_id: 100,
					position: 12,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true",
						expression_details: {
							ui_expr: "concat('[NOTE] ', {{special_notes}})",
							form_fields: ["special_notes"]
						}
					},
					choices: [],
					nested_fields: []
				}
			]
		},
		// Pre-calculated formula field values (as returned by backend)
		custom_fields: {
			unit_price: 25.00,
			item_quantity: 5,
			formula_total_cost: 125,
			first_name: "John",
			last_name: "Doe",
			formula_full_name: "JohnDoe",
			formula_is_high_value: true,
			formula_discounted_price: 112.5,
			formula_delivery_date: "2025-01-03",
			formula_processing_datetime: "2024-12-06T10:00:00",
			special_notes: "@#$% Special & <Notes>",
			formula_formatted_notes: "[NOTE] @#$% Special & <Notes>"
		}
	},
	// Additional item (bundle item) - sibling of item 13, linked by same service_request_id
	// Additional items are rendered as separate cards in the requested items list
	{
		id: 14,
		item_id: 101,
		from_date: null,
		to_date: null,
		location: null,
		quantity: 1,
		service_request_id: 12,
		ticket_id: 12,
		remarks: null,
		is_parent: false,
		stage: {
			id: 1,
			name: "Requested"
		},
		fulfilled: false,
		fulfilled_quantity: 0,
		cost: null,
		document_fulfilled: false,
		item: {
			id: 101,
			name: "Additional Item with Formula Fields",
			display_id: 101,
			product_id: null,
			deleted: false,
			item_type: {
				id: 1,
				name: "permanent"
			},
			ci_type_id: 25,
			ci_type: {
				id: 25,
				name: "laptop_1",
				label: "Laptop"
			},
			product: {},
			cost_visibility: true,
			quantity_visibility: true,
			icon_detail: {
				name: "services-default.png",
				type: "image/png"
			},
			application_id: null,
			short_description: "Additional item (bundle item) with formula fields",
			description: "<p>This is an additional item with its own formula fields for testing formula rendering in bundle items.</p>",
			custom_fields: [
				// Input field - Accessory Price
				{
					id: "bundle-input-price",
					label: "Accessory Price",
					name: "accessory_price",
					field_type: "custom_decimal",
					type: 1010,
					item_id: 101,
					position: 1,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false"
					},
					choices: [],
					nested_fields: []
				},
				// Input field - Accessory Quantity
				{
					id: "bundle-input-quantity",
					label: "Accessory Quantity",
					name: "accessory_quantity",
					field_type: "custom_number",
					type: 1004,
					item_id: 101,
					position: 2,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false"
					},
					choices: [],
					nested_fields: []
				},
				// Formula field - Accessory Total
				{
					id: "bundle-formula-total",
					label: "Accessory Total",
					name: "formula_accessory_total",
					field_type: "custom_decimal",
					type: 1010,
					item_id: 101,
					position: 3,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true",
						expression_details: {
							ui_expr: "({{accessory_price}}*{{accessory_quantity}})",
							form_fields: ["accessory_price", "accessory_quantity"]
						}
					},
					choices: [],
					nested_fields: []
				}
			]
		},
		custom_fields: {
			accessory_price: 37.50,
			accessory_quantity: 2,
			formula_accessory_total: 75.00
		}
	},
	// Dedicated requested item for formula field tests (TC-617866xx)
	{
		id: 999,
		name: 'Formula Test Item',
		cost: '100.00',
		service_request_id: 999,
		ticket_id: 999,
		item_id: 999,
		from_date: null,
		to_date: null,
		fulfilled: false,
		fulfilled_quantity: 0,
		parent: true,
		is_parent: true,
		quantity: 1,
		remarks: null,
		stage: { id: 1, name: 'Requested' },
		custom_fields: {},
		item: {
			id: 999,
			name: 'Formula Test Item',
			display_id: 999,
			deleted: false,
			cost_visibility: true,
			quantity_visibility: true,
			item_type: { id: 1, name: 'permanent' },
			custom_fields: []
		}
	},

	// Requested item with custom Attachment fields for integration testing
	{
		id: 15,
		item_id: 31,
		from_date: null,
		to_date: null,
		location: null,
		quantity: 1,
		service_request_id: 12,
		ticket_id: 12,
		remarks: null,
		is_parent: true,
		stage: {
			id: 1,
			name: "Requested"
		},
		fulfilled: false,
		fulfilled_quantity: 0,
		cost: "150.00",
		document_fulfilled: false,
		item: {
			id: 31,
			name: "Custom Attachment Field Test Item",
			display_id: 31,
			product_id: null,
			deleted: false,
			item_type: {
				id: 1,
				name: "permanent"
			},
			ci_type_id: 25,
			ci_type: {
				id: 25,
				name: "laptop_1",
				label: "Laptop"
			},
			product: {},
			cost_visibility: true,
			quantity_visibility: true,
			icon_detail: {
				name: "services-default.png",
				type: "image/png"
			},
			application_id: null,
			short_description: "Service item with formula fields for testing",
			description: "<p>This service item contains various formula field types for integration testing.</p>",
			custom_fields: [
				{
				    "created_at": "2025-12-16T11:37:44+05:30",
				    "deleted": false,
				    "description": null,
				    "id": "b0a2947d-410b-433a-9bcc-0d8b6c41d33a",
				    "label": "CUSTOM ATTACHMENT",
				    "name": "attachment_outside",
				    "updated_at": "2026-01-02T00:59:40+05:30",
				    "field_options": {
				        "visible_in_agent_portal": "true",
				        "pdf": "true",
				        "im_api_name": "software_installation::adobe_illustrator_cc::attachment_outside",
				        "required_for_create": "false",
				        "allowed_file_types": "[\".pdf\",\".png\",\".doc\",\".jpg\",\".txt\",\".docx\",\".ppt\",\".ppsx\"]",
				        "max_attachment_limit": "5",
				        "requester_can_edit": "true",
				        "visible_in_public": "false",
				        "required_for_closure": "false",
				        "displayed_to_approver": "true",
				        "displayed_to_requester": "true",
				        "placeholder": "&lt;span class=\"btn-link link-btn\"&gt;Upload files&amp;nbsp;&lt;/span&gt; or Drag and drop here"
				    },
				    "visible_in_portal": true,
				    "field_type": "custom_attachment",
				    "item_id": 31,
				    "position": 1,
				    "required": true,
				    "choices": [],
				    "archived": false,
				    "reference": {
				        "form_id": null,
				        "field_id": null,
				        "field_options": {},
				        "validations": {}
				    },
				    "nested_fields": []
				},
				{
					"created_at": "2025-12-16T10:33:48+05:30",
					"deleted": false,
					"description": null,
					"id": "cb27d971-9cb5-4511-bba2-248a22a2ff71",
					"label": "sections",
					"name": "",
					"updated_at": "2026-01-04T18:54:58+05:30",
					"field_options": {
					    "visible_in_agent_portal": "true",
					    "pdf": "true",
					    "im_api_name": "software_installation::adobe_illustrator_cc::cf_dd",
					    "required_for_create": "false",
					    "requester_can_edit": "true",
					    "visible_in_public": "false",
					    "required_for_closure": "false",
					    "section_info": "[{\"sectionFields\":[\"cNGmf6lFByEktDqxp2C3V4eDoUHWexf1\"],\"sectionChoices\":[\"First Choice\"]},{\"sectionFields\":[\"JjW9pePdNoHyTzrtPNXSDxzLYAKtEK7C\"],\"sectionChoices\":[\"Second choice\"]}]",
					    "displayed_to_approver": "true",
					    "isSection": "true",
					    "displayed_to_requester": "true",
					    "placeholder": ""
					},
					"visible_in_portal": true,
					"field_type": "custom_dropdown",
					"item_id": 31,
					"position": 2,
					"required": false,
					"choice_obj": [
					    {
					        "id": "0ef64c1c-8e2f-48c6-a1bd-584eea97c9cd",
					        "value": "First Choice"
					    },
					    {
					        "id": "1be13908-9e5f-426f-a50f-dde744b40742",
					        "value": "Second choice"
					    }
					],
					"choices": [
					    [
					        "First Choice",
					        "First Choice"
					    ],
					    [
					        "Second choice",
					        "Second choice"
					    ]
					],
					"archived": false,
					"reference": {
					    "form_id": null,
					    "field_id": null,
					    "field_options": {},
					    "validations": {}
					},
					"nested_fields": [],
					"sections": [
					    {
					        "name": "First Choice",
					        "fields": [
					            {
					                "created_at": "2025-12-16T11:53:06+05:30",
					                "deleted": false,
					                "description": null,
					                "id": "cNGmf6lFByEktDqxp2C3V4eDoUHWexf1",
					                "label": "Attach files 1",
					                "name": "aaaa",
					                "updated_at": "2026-01-02T00:59:21+05:30",
					                "field_options": {
					                    "visible_in_agent_portal": "true",
					                    "pdf": "true",
					                    "im_api_name": "software_installation::adobe_illustrator_cc::aaaa",
					                    "required_for_create": "false",
					                    "allowed_file_types": "[]",
					                    "max_attachment_limit": "1",
					                    "requester_can_edit": "true",
					                    "visible_in_public": "false",
					                    "required_for_closure": "false",
					                    "displayed_to_approver": "true",
					                    "displayed_to_requester": "true",
					                    "placeholder": "&lt;span class=\"btn-link link-btn\"&gt;Upload files&amp;nbsp;&lt;/span&gt; or Drag and drop here"
					                },
					                "visible_in_portal": true,
					                "field_type": "custom_attachment",
					                "item_id": 31,
					                "position": 3,
					                "required": true,
					                "choices": [],
					                "archived": false,
					                "reference": {
					                    "form_id": null,
					                    "field_id": null,
					                    "field_options": {},
					                    "validations": {}
					                },
					                "nested_fields": []
					            }
					        ]
					    },
					    {
					        "name": "Second choice",
					        "fields": [
					            {
					                "created_at": "2025-12-16T12:11:38+05:30",
					                "deleted": false,
					                "description": null,
					                "id": "JjW9pePdNoHyTzrtPNXSDxzLYAKtEK7C",
					                "label": "Attach file2",
					                "name": "attach_file2",
					                "updated_at": "2026-01-02T00:59:40+05:30",
					                "field_options": {
					                    "visible_in_agent_portal": "true",
					                    "pdf": "true",
					                    "im_api_name": "software_installation::adobe_illustrator_cc::attach_file2",
					                    "required_for_create": "false",
					                    "allowed_file_types": "[\".docx\",\".pdf\",\".doc\",\".pps\",\".ppt\"]",
					                    "max_attachment_limit": "2",
					                    "requester_can_edit": "true",
					                    "visible_in_public": "false",
					                    "required_for_closure": "false",
					                    "displayed_to_approver": "true",
					                    "displayed_to_requester": "true",
					                    "placeholder": "&lt;span class=\"btn-link link-btn\"&gt;Upload files&amp;nbsp;&lt;/span&gt; or Drag and drop here"
					                },
					                "visible_in_portal": true,
					                "field_type": "custom_attachment",
					                "item_id": 31,
					                "position": 3,
					                "required": false,
					                "choices": [],
					                "archived": false,
					                "reference": {
					                    "form_id": null,
					                    "field_id": null,
					                    "field_options": {},
					                    "validations": {}
					                },
					                "nested_fields": []
					            }
					        ]
					    }
					]
				},
				{
				    "created_at": "2025-12-16T11:37:44+05:30",
				    "deleted": false,
				    "description": null,
				    "id": "b0a2947d-410b-433a-9bcc-0d8b6c41d33a",
				    "label": "EMPTY ATTACHMENT",
				    "name": "empty_attachment",
				    "updated_at": "2026-01-02T00:59:40+05:30",
				    "field_options": {
				        "visible_in_agent_portal": "true",
				        "pdf": "true",
				        "im_api_name": "software_installation::adobe_illustrator_cc::custom_attachment",
				        "required_for_create": "false",
				        "allowed_file_types": "[\".pdf\",\".png\",\".doc\",\".jpg\",\".txt\",\".docx\",\".ppt\",\".ppsx\"]",
				        "max_attachment_limit": "5",
				        "requester_can_edit": "true",
				        "visible_in_public": "false",
				        "required_for_closure": "false",
				        "displayed_to_approver": "true",
				        "displayed_to_requester": "true",
				        "placeholder": "&lt;span class=\"btn-link link-btn\"&gt;Upload files&amp;nbsp;&lt;/span&gt; or Drag and drop here"
				    },
				    "visible_in_portal": true,
				    "field_type": "custom_attachment",
				    "item_id": 31,
				    "position": 4,
				    "required": true,
				    "choices": [],
				    "archived": false,
				    "reference": {
				        "form_id": null,
				        "field_id": null,
				        "field_options": {},
				        "validations": {}
				    },
				    "nested_fields": []
				}
			]
		},
		
		custom_fields: {
			aaaa: [
				{
				    "id": 586,
				    "created_at": "2026-01-05T00:25:16+05:30",
				    "updated_at": "2026-01-05T00:25:28+05:30",
				    "name": "Screenshot 2025-12-30 at 16.15.55.png",
				    "size": 200,
				    "content_type": "image/png",
				    "attachable_type": "Catalog::RequestedItem",
				    "parent_id": 40,
				    "has_access": true,
				    "canonical_path": "/itil/attachments/586"
				}
			],
			attachment_outside: [
				{
				    "id": 583,
				    "created_at": "2026-01-02T06:36:08+05:30",
				    "updated_at": "2026-01-02T06:36:21+05:30",
				    "name": "Screenshot 2025-12-30 at 16.15.55.png",
				    "size": 20971520,
					"content_file_size": 20971520,
				    "content_type": "image/png",
				    "attachable_type": "Catalog::RequestedItem",
				    "parent_id": 40,
				    "has_access": true,
				    "canonical_path": "/itil/attachments/583"
				},
				{
				    "id": 584,
				    "created_at": "2026-01-02T06:36:14+05:30",
				    "updated_at": "2026-01-02T06:36:21+05:30",
				    "name": "Screenshot 2025-12-30 at 16.15.38.png",
				    "size": 20969472,
					"content_file_size": 20969472,
				    "content_type": "image/png",
				    "attachable_type": "Catalog::RequestedItem",
				    "parent_id": 40,
				    "has_access": true,
				    "canonical_path": "/itil/attachments/584"
				}
			]	
		}, 
		attachments: []
	},
	// Requested item with shared(derived) RTE + Attachment fields
	{
		id: 16,
		item_id: 777,
		from_date: null,
		to_date: null,
		location: null,
		quantity: 1,
		service_request_id: 12,
		ticket_id: 12,
		remarks: null,
		is_parent: false,
		stage: { id: 1, name: "Requested" },
		fulfilled: false,
		fulfilled_quantity: 0,
		cost: "0.00",
		document_fulfilled: false,
		item: {
			id: 777,
			name: "Shared Fields Print Test Item",
			display_id: 777,
			product_id: null,
			deleted: false,
			item_type: { id: 1, name: "permanent" },
			ci_type: {},
			product: {},
			cost_visibility: true,
			quantity_visibility: true,
			icon_detail: { name: "services-default.png", type: "image/png" },
			description: "<p>Contains shared (derived) fields for print testing</p>",
			custom_fields: [
				{
					id: "shared-rte",
					label: "Shared RTE",
					name: "shared_rte",
					field_type: "custom_rich_text",
					item_id: 777,
					position: 1,
					required: false,
					derived: true,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false"
					},
					choices: [],
					nested_fields: []
				},
				{
					id: "shared-attachment",
					label: "Shared Attachment",
					name: "shared_attachment",
					field_type: "custom_attachment",
					item_id: 777,
					position: 2,
					required: false,
					derived: true,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false"
					},
					choices: [],
					nested_fields: []
				},
				{
					id: "shared-formula-total-cost",
					label: "Total Cost",
					name: "shared_formula_total_cost",
					field_type: "custom_number",
					type: 1004,
					item_id: 777,
					position: 3,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true",
						expression_details: { ui_expr: "({{unit_price}}*{{item_quantity}})", form_fields: ["unit_price", "item_quantity"] }
					},
					choices: [],
					nested_fields: []
				},
				
			]
		},
		custom_fields: {
			shared_rte: "<p><strong>Shared RTE bold</strong> and <em>italic</em></p>",
			shared_attachment: [
				{ name: "SharedAttachmentOne.png" },
				{ name: "SharedAttachmentTwo.pdf" }
			],
			shared_formula_total_cost: 125
		}
	},
	{
		id: 17,
		item_id: 777,
		from_date: null,
		to_date: null,
		location: null,
		quantity: 1,
		service_request_id: 12,
		ticket_id: 12,
		remarks: null,
		is_parent: false,
		stage: { id: 1, name: "Requested" },
		fulfilled: false,
		fulfilled_quantity: 0,
		cost: "0.00",
		document_fulfilled: false,
		item: {
			id: 778,
			name: "Child Bundle Item",	
			display_id: 778,
			product_id: null,
			deleted: false,
			item_type: { id: 1, name: "permanent" },
			ci_type: {},
			product: {},
			cost_visibility: true,
			quantity_visibility: true,
			icon_detail: { name: "services-default.png", type: "image/png" },
			description: "<p>Contains bundle fields for print testing</p>",
			custom_fields: [
				{
					id: "formula-total-cost",
					label: "Total Cost",
					name: "formula_total_cost",
					field_type: "custom_number",
					type: 1004,
					item_id: 778,
					position: 3,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true",
						expression_details: { ui_expr: "({{unit_price}}*{{item_quantity}})", form_fields: ["unit_price", "item_quantity"] }
					},
					choices: [],
					nested_fields: []
				},
				{
					id: "bundle-rte",
					label: "Bundle RTE",
					name: "bundle_rte",
					field_type: "custom_rich_text",
					type: 1008,
					item_id: 778,
					position: 4,
					required: false,
					field_options: { visible_in_agent_portal: "true", pdf: "true", visible_in_public: "false" },
					choices: [],
					nested_fields: []
				},
				{
					id: "bundle-attachment",
					label: "Bundle Attachment",
					name: "bundle_attachment",
					field_type: "custom_attachment",
					type: 1017,
					item_id: 778,
					position: 5,
					required: false,
					field_options: { visible_in_agent_portal: "true", pdf: "true", visible_in_public: "false" },
					choices: [],
					nested_fields: []
				},
				{
					id: "bundle-dynamic-dropdown",
					label: "dynamic dropdown",
					name: "dynamic_dropdown",
					field_type: "custom_dropdown",
					type: 1003,
					item_id: 778,
					position: 1,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						required_for_create: "false",
						requester_can_edit: "true",
						required_for_closure: "false",
						displayed_to_requester: "true",
						placeholder: "",
						section_info: "[{\"sectionFields\":[\"secTextFieldId778\",\"secRteFieldId778\",\"secAttachmentFieldId778\",\"secFormulaFieldId778\"],\"sectionChoices\":[\"First Choice\"]}]",
						isSection: "true"
					},
					choices: [
						["First Choice", "First Choice"],
						["Second Choice", "Second Choice"]
					],
					nested_fields: [],
					sections: [
						{
							name: "First Choice",
							fields: [
								{
									created_at: "2024-05-06T07:23:49+05:30",
									deleted: false,
									description: null,
									id: "secTextFieldId778",
									label: "section text",
									name: "section_text",
									updated_at: "2024-05-06T07:23:49+05:30",
									field_options: {
										visible_in_agent_portal: "true",
										pdf: "true",
										im_api_name: "child_bundle_item::cf_section_text",
										required_for_create: "false",
										requester_can_edit: "true",
										visible_in_public: "false",
										required_for_closure: "false",
										displayed_to_requester: "true",
										placeholder: ""
									},
									visible_in_portal: true,
									field_type: "custom_text",
									item_id: 778,
									position: 1,
									required: false,
									choices: [],
									nested_fields: []
								},
								{
									created_at: "2024-05-06T07:23:49+05:30",
									deleted: false,
									description: null,
									id: "secRteFieldId778",
									label: "section rte",
									name: "section_rte",
									updated_at: "2024-05-06T07:23:49+05:30",
									field_options: {
										visible_in_agent_portal: "true",
										pdf: "true",
										im_api_name: "child_bundle_item::cf_section_rte",
										required_for_create: "false",
										requester_can_edit: "true",
										visible_in_public: "false",
										required_for_closure: "false",
										displayed_to_requester: "true",
										placeholder: ""
									},
									visible_in_portal: true,
									field_type: "custom_rich_text",
									item_id: 778,
									position: 2,
									required: false,
									choices: [],
									nested_fields: []
								},
								{
									created_at: "2024-05-06T07:23:49+05:30",
									deleted: false,
									description: null,
									id: "secAttachmentFieldId778",
									label: "section attachment",
									name: "section_attachment",
									updated_at: "2024-05-06T07:23:49+05:30",
									field_options: {
										visible_in_agent_portal: "true",
										pdf: "true",
										im_api_name: "child_bundle_item::cf_section_attachment",
										required_for_create: "false",
										requester_can_edit: "true",
										visible_in_public: "false",
										required_for_closure: "false",
										displayed_to_requester: "true",
										placeholder: ""
									},
									visible_in_portal: true,
									field_type: "custom_attachment",
									item_id: 778,
									position: 3,
									required: false,
									choices: [],
									nested_fields: []
								},
								{
									created_at: "2024-05-06T07:23:49+05:30",
									deleted: false,
									description: null,
									id: "secFormulaFieldId778",
									label: "section total cost",
									name: "section_formula_total_cost",
									updated_at: "2024-05-06T07:23:49+05:30",
									field_options: {
										visible_in_agent_portal: "true",
										pdf: "true",
										im_api_name: "child_bundle_item::cf_section_formula_total_cost",
										required_for_create: "false",
										requester_can_edit: "true",
										visible_in_public: "false",
										required_for_closure: "false",
										displayed_to_requester: "true",
										placeholder: "",
										formula: "true",
										expression_details: {
											ui_expr: "999",
											form_fields: []
										}
									},
									visible_in_portal: true,
									field_type: "custom_number",
									item_id: 778,
									position: 4,
									required: false,
									choices: [],
									nested_fields: []
								}
							]
						}
					]
				}
			]
		},
		custom_fields: {
			dynamic_dropdown: "First Choice",
			section_text: "dummy text",
			section_rte: "<p><strong>Section RTE bold</strong> and <em>italic</em></p>",
			section_attachment: [
				{ name: "SectionAttachmentOne.png" },
				{ name: "SectionAttachmentTwo.pdf" }
			],
			section_formula_total_cost: 999,
			formula_total_cost: 125,
			bundle_rte: "<p><strong>Bundle RTE bold</strong> and <em>italic</em></p>",
			bundle_attachment: [{ name: "BundleParent_File1.png" }, { name: "BundleParent_File2.pdf" }]
		}
	},
	{
		id: 18,
		item_id: 779,
		from_date: null,
		to_date: null,
		location: null,
		quantity: 1,
		service_request_id: 12,
		ticket_id: 12,
		remarks: null,
		is_parent: false,
		stage: { id: 1, name: "Requested" },
		fulfilled: false,
		fulfilled_quantity: 0,
		cost: "0.00",
		document_fulfilled: false,
		item: {
			id: 779,
			name: "Formula Field Output Type Test Item",
			display_id: 779,
			product_id: null,
			deleted: false,
			item_type: { id: 1, name: "permanent" },
			ci_type: {},
			product: {},
			cost_visibility: true,
			quantity_visibility: true,
			icon_detail: { name: "services-default.png", type: "image/png" },
			description: "<p>Contains formula output field types for read-only ticket details testing.</p>",
			custom_fields: [
				{
					id: "formula-test-input-number",
					label: "Input Number",
					name: "formula_test_input_number",
					field_type: "custom_number",
					type: 1004,
					item_id: 779,
					position: 1,
					required: false,
					field_options: { visible_in_agent_portal: "true", pdf: "true", visible_in_public: "false" },
					choices: [],
					nested_fields: []
				},
				{
					id: "formula-test-input-text",
					label: "Input Text",
					name: "formula_test_input_text",
					field_type: "custom_text",
					type: 1001,
					item_id: 779,
					position: 2,
					required: false,
					field_options: { visible_in_agent_portal: "true", pdf: "true", visible_in_public: "false" },
					choices: [],
					nested_fields: []
				},
				{
					id: "formula-test-number",
					label: "Formula Number",
					name: "formula_test_number",
					field_type: "custom_number",
					type: 1004,
					item_id: 779,
					position: 3,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true"
					},
					choices: [],
					nested_fields: []
				},
				{
					id: "formula-test-decimal",
					label: "Formula Decimal",
					name: "formula_test_decimal",
					field_type: "custom_decimal",
					type: 1010,
					item_id: 779,
					position: 4,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true"
					},
					choices: [],
					nested_fields: []
				},
				{
					id: "formula-test-string",
					label: "Formula String",
					name: "formula_test_string",
					field_type: "custom_text",
					type: 1001,
					item_id: 779,
					position: 5,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true"
					},
					choices: [],
					nested_fields: []
				},
				{
					id: "formula-test-boolean",
					label: "Formula Boolean",
					name: "formula_test_boolean",
					field_type: "custom_checkbox",
					type: 1006,
					item_id: 779,
					position: 6,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true"
					},
					choices: [],
					nested_fields: []
				},
				{
					id: "formula-test-date",
					label: "Formula Date",
					name: "formula_test_date",
					field_type: "custom_date",
					type: 1018,
					item_id: 779,
					position: 7,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true",
						date_only: true
					},
					choices: [],
					nested_fields: []
				},
				{
					id: "formula-test-datetime",
					label: "Formula DateTime",
					name: "formula_test_datetime",
					field_type: "custom_date_time",
					type: 1007,
					item_id: 779,
					position: 8,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true"
					},
					choices: [],
					nested_fields: []
				},
				{
					id: "formula-test-empty",
					label: "Formula Empty",
					name: "formula_test_empty",
					field_type: "custom_text",
					type: 1001,
					item_id: 779,
					position: 9,
					required: false,
					field_options: {
						visible_in_agent_portal: "true",
						pdf: "true",
						visible_in_public: "false",
						formula: "true"
					},
					choices: [],
					nested_fields: []
				}
			]
		},
		custom_fields: {
			formula_test_input_number: 10,
			formula_test_input_text: "Test",
			formula_test_number: 30,
			formula_test_decimal: 22.5,
			formula_test_string: "Result: Test",
			formula_test_boolean: true,
			formula_test_date: "2025-01-15",
			formula_test_datetime: "2025-01-15T14:30:00",
			formula_test_empty: null
		}
	},
];

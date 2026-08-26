const employeeOnboardingData = [
	{
		name: "actor_2",
		label: "Reporting Manager",
		value: "Andrea <andrea@yopmail.com>",
		type: 501
	},
	{
		name: "cf_employee_name",
		label: "Employee Name",
		value: "Andrea onb't ~!@#$%^&*()_+{}|:\"&lt;&gt;?,./;'[]\\-=",
		type: 1001
	},
	{
		name: "cf_job_title",
		label: "Job Title",
		value: "SDE-1",
		type: 1001
	},
	{
		name: "cf_date_of_joining",
		label: "Date of joining",
		value: "30-05-2024",
		type: 1007,
		date_only: true
	},
	{
		name: "cf_drp",
		label: "drp",
		value: "First choice !@#~`$%^&*()_+-={}[]|\\;':\"&lt;&gt;,.?/",
		type: 1003
	},
	{
		name: "msf_multi_user",
		label: "multi user",
		value: "Andrea <andrea@freshservice.com>, agent1 agent1 <agent1@yopmail.com>, Jack <jack@freshservice.com>",
		type: 502
	},
	{
		name: "cf_url",
		label: "url",
		value: '<a href="https://fsl2warriors.freshservice.com/support/employee_offboarding/new" target="_blank" rel="noreferrer">https://fsl2warriors.freshservice.com/support/employee_offboarding/new</a>',
		type: 1009
	},
	{
		name: "msf_multi_srp",
		label: "multi srp",
		value: [
			"First Choice",
			"Second Choice",
			"Third Choice !@#$%^&*()`-=_+[]{}|\\;':\"&lt;&gt;?,./"
		],
		type: 1019
	},
	{
		name: "cf_para",
		label: "para",
		value: "Lorem Ipsum has been the industry standard dummy text ever since the 1500s, when an unknown printer took a galley of type and scrambled it to make a type specimen book",
		type: 1008
	},
	{
		name: "cf_chk",
		label: "chk",
		value: true,
		type: 1006
	},
	{
		name: "cf_attach",
		label: "attach (File size < 40MB)",
		value: [],
		type: 1014
	},
	{
		name: "cf_date_time",
		label: "date time",
		value: "16-05-2024  5:15 PM",
		type: 1007,
		date_only: false
	},
	{
		name: "cf_attch_field",
		label: "attch field",
		value: [
			{
				attachable_type: "OnboardingData",
				attachment_url: "https://v2esmorg1int17121.attachments.freshgenie.com/873/original/b-logo-green.png?response-content-type=image/png&Expires=1704546335&Signature=WsACAcgwvbMPb3QY9~FcgKTgA5jSwRue5a-ROZcYsd9NYpIvoEPecGA1vLV1ZZbMq~2GVDI89D~jIsZp6EJ4aFDkqR-MD7hEJYtdflZsgCeqtGpwLfnGgJp3SCcZ4E2yAJ7bQocHlBMq73dlJX-n7XxPZws3fHorOSUUzL~ygW~2KoyzmKrTsni9dVl~OxwfMQTJS4DV3UeHuk1BzfYmhjgmY~m1v~S-15ehPpkLbdBRC-AT~-khN6bmSyNVktaIstxTdVVfH~r4gO6qHqJ8sm9-ZEosjvu1VLv7hTH1xHLpxcmG2Gy9AFV~rjzzw4e0BeF3QbAIza6LjWOibT2sQA__&Key-Pair-Id=K1A1YPEKN10RSV",
				canonical_path: "/itil/attachments/378",
				canonical_url: "https://v2esmorg1int17121.freshcsk.com/itil/attachments/378",
				content_type: "image/png",
				created_at: "2024-01-03T17:25:14+05:30",
				id: 378,
				name: "b-logo-green.png",
				parent_id: 21700,
				size: 20341,
				updated_at: "2024-01-03T17:25:21+05:30"
			}
		],
		type: 1014
	}
]

const employeeOffboardingData = {
    field_data: [
        {
            name: "cf_employee_email",
            label: "Employee Email",
            value: "Andrea <andrea@freshservice.com>",
            type: 501
        },
        {
            name: "cf_employee_name",
            label: "Employee Name",
            value: "Andrea&#39;s &lt;script&gt;alert&lt;/script&gt; ~!@#$%^&amp;*()_+{}|:&lt;&gt;?,./;&#39;[]",
            type: 1001
        },
        {
            name: "cf_department",
            label: "Department",
            value: "HR",
            type: 501
        },
        {
            name: "cf_last_working_date_date",
            label: "Last working date",
            value: "28-05-2024",
            type: 1007,
            date_only: true
        },
		{
			name: "cf_url",
			label: "url",
			value: '<a href="https://fsl2warriors.freshservice.com/support/employee_offboarding/new" target="_blank" rel="noreferrer">https://fsl2warriors.freshservice.com/support/employee_offboarding/new</a>',
			type: 1009
		},
        {
            name: "msf_multi",
            label: "multi",
            value: [
                "First Choice",
				"Second Choice",
				"Third Choice !@#$%^&*()`-=_+[]{}|\\;':\"&lt;&gt;?,./"
            ],
            type: 1019
        },
        {
            name: "msf_multi_user",
            label: "multi user",
            value: "agent1 agent1 <agent1@yopmail.com>, Andrea <andrea@freshservice.com>",
            type: 502
        },
        {
            name: "cf_chk",
            label: "chk",
            value: true,
            type: 1006
        },
        {
            name: "cf_para",
            label: "para",
            value: "test&#39;t &lt;script&gt;alert&lt;/script&gt; ~!@#$%^&amp;*()_+{}|:&quot;&lt;&gt;?,./;&#39;[]\\ &lt;b&gt;test&lt;/b&gt;",
            type: 1008
        },
        {
            name: "cf_num",
            label: "num",
            value: "23456",
            type: 1021
        },
        {
            name: "cf_dec",
            label: "dec",
            value: "22.2",
            type: 1010
        },
        {
			name: "cf_attach",
			label: "attach (File size < 40MB)",
			value: [],
			type: 1014
		},
        {
			name: "cf_attch_field",
			label: "attch field",
			value: [
				{
					attachable_type: "OnboardingData",
					attachment_url: "https://v2esmorg1int17121.attachments.freshgenie.com/873/original/b-logo-green.png?response-content-type=image/png&Expires=1704546335&Signature=WsACAcgwvbMPb3QY9~FcgKTgA5jSwRue5a-ROZcYsd9NYpIvoEPecGA1vLV1ZZbMq~2GVDI89D~jIsZp6EJ4aFDkqR-MD7hEJYtdflZsgCeqtGpwLfnGgJp3SCcZ4E2yAJ7bQocHlBMq73dlJX-n7XxPZws3fHorOSUUzL~ygW~2KoyzmKrTsni9dVl~OxwfMQTJS4DV3UeHuk1BzfYmhjgmY~m1v~S-15ehPpkLbdBRC-AT~-khN6bmSyNVktaIstxTdVVfH~r4gO6qHqJ8sm9-ZEosjvu1VLv7hTH1xHLpxcmG2Gy9AFV~rjzzw4e0BeF3QbAIza6LjWOibT2sQA__&Key-Pair-Id=K1A1YPEKN10RSV",
					canonical_path: "/itil/attachments/378",
					canonical_url: "https://v2esmorg1int17121.freshcsk.com/itil/attachments/378",
					content_type: "image/png",
					created_at: "2024-01-03T17:25:14+05:30",
					id: 378,
					name: "b-logo-green.png",
					parent_id: 21700,
					size: 20341,
					updated_at: "2024-01-03T17:25:21+05:30"
				}
			],
			type: 1014
		}
    ],
    asset_data: {
        assets_form_data: [
            {
                76000213036: {
                    form_data: [
                        {
                            id: "76000213036",
                            name: "cf_select_action_that_needs_to_be_taken_for_this_asset",
                            type: 1003,
                            label: "Select action that needs to be taken for this asset",
                            value: "Transfer Ownership",
                            options: "dynamic",
                            choiceId: "64ba61e2-5a1f-4ca5-8b7c-d9415db0ec68",
                            options_meta: [
                                {
                                    id: "jmEVxMzJzGxFFa6rdaWVi8vNMXOQqfFb",
                                    name: "cf_transfer_ownership_to",
                                    text: "agent2 agent2 <agent2@yopmail.com>",
                                    type: 501,
                                    label: "Transfer ownership to",
                                    value: "76000277443",
                                    datasource: "5",
                                    field_options: {
                                        pdf: "true",
                                        link: "/lookup_choices",
                                        conditions: {agent:[], requester:[]},
                                        data_source: "5",
                                        same_as_agent: "true",
                                        visible_in_portal: "true",
                                        visible_in_public: "false",
                                        required_for_create: "false",
                                        required_for_closure: "false"
                                    }
                                }
                            ]
                        }
                    ],
                    asset_name: "Andrea's Laptop",
                    workspace_id: 8
                }
            }
        ],
		common_fields: [
		  {
			id: "e2d06292-8c43-4c96-b700-73b577147f95",
			name: "cf_software_user1",
			type: 1001,
			label: "Software user1",
			value: "Software common field user1"
		  },
		  {
			id: "e550d461-bf77-4c2f-b0b7-4cafbe7afc9e",
			name: "cf_software_user_2",
			type: 1008,
			label: "Software User 2",
			value: "Software common field user2"
		  }
		]
    },
    software_data: {
		3: {
		  form_data: [
			{
			  id: "3",
			  name: "cf_select_action_that_needs_to_be_taken_for_this_software",
			  type: 1003,
			  label: "Select action that needs to be taken for this software",
			  value: "Transfer Ownership",
			  options: "dynamic",
			  choiceId: "45da6d14-8eff-41b0-a3fb-89e55a71c707",
			  options_meta: [
				{
				  id: "lJsiLObe1pRhEmqapo4ru6HrEnBEbR9h",
				  name: "cf_transfer_ownership_to",
				  type: 501,
				  label: "Transfer ownership to",
				  value: "esmuser <hari.fw.testing@gmail.com>"
				},
				{
				  id: "lJsiLObe1pRhEmqapo4ru6HrEnBEbR9h",
				  name: "cf_transfer_ownership_to",
				  type: 501,
				  label: "Transfer ownership to",
				  value: "esmuser <hari.fw.testing@gmail.com>"
				},
				{
				  id: "7SB7XhMUxIBIsJ8oO7kEB5037Po7CiCV",
				  name: "cf_software_user_name",
				  type: 1001,
				  label: "Software user name",
				  value: "Software Freshservice 1111"
				}
			  ]
			}
		  ],
		  workspace_id: 2,
		  software_name: "Freshservice"
		},
		4: {
		  form_data: [
			{
			  id: "4",
			  name: "cf_select_action_that_needs_to_be_taken_for_this_software",
			  type: 1003,
			  label: "Select action that needs to be taken for this software",
			  value: "Transfer Ownership",
			  options: "dynamic",
			  choiceId: "45da6d14-8eff-41b0-a3fb-89e55a71c707",
			  options_meta: [
				{
				  id: "lJsiLObe1pRhEmqapo4ru6HrEnBEbR9h",
				  name: "cf_transfer_ownership_to",
				  type: 501,
				  label: "Transfer ownership to",
				  value: "esmuser <hari.fw.testing@gmail.com>"
				},
				{
				  id: "lJsiLObe1pRhEmqapo4ru6HrEnBEbR9h",
				  name: "cf_transfer_ownership_to",
				  type: 501,
				  label: "Transfer ownership to",
				  value: "esmuser <hari.fw.testing@gmail.com>"
				},
				{
				  id: "7SB7XhMUxIBIsJ8oO7kEB5037Po7CiCV",
				  name: "cf_software_user_name",
				  type: 1001,
				  label: "Software user name",
				  value: "Software MS 2345"
				}
			  ]
			}
		  ],
		  workspace_id: 2,
		  software_name: "Microsoft Office 365"
		},
		common_fields: [
		  {
			id: "e2d06292-8c43-4c96-b700-73b577147f95",
			name: "cf_software_user1",
			type: 1001,
			label: "Software user1",
			value: "Software common field user1"
		  },
		  {
			id: "e550d461-bf77-4c2f-b0b7-4cafbe7afc9e",
			name: "cf_software_user_2",
			type: 1008,
			label: "Software User 2",
			value: "Software common field user2"
		  }
		]
	}
}

const getTransformedEofData = () => {
	const eofData = JSON.parse(JSON.stringify(employeeOffboardingData));
	let fieldData = eofData.field_data;
	let attachField = fieldData.find(f => f.name === 'cf_attch_field');
	eofData.asset_data.common_fields = [...eofData.asset_data.common_fields, ...fieldData];
	// Create multiple attachments
	while(attachField?.value?.length < 6) {
		attachField.value.push(attachField.value[0]);
	}

	return eofData;
}

export { employeeOnboardingData, employeeOffboardingData, getTransformedEofData };

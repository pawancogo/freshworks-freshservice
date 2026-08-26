const PLACEHOLDERS_LIST= intl => ([
	{
			"category": intl.t("portal_designer.placeholders.requester"),
			"placeholders": [
					{
							"name": intl.t("portal_designer.placeholders.requester_name"),
							"value": "{{user_info.full_name}}"
					},
					{
							"name": intl.t("portal_designer.placeholders.requester_first_name"),
							"value": "{{user_info.first_name}}"
					},
					{
							"name": intl.t("portal_designer.placeholders.requester_last_name"),
							"value": "{{user_info.last_name}}"
					},
					{
							"name": intl.t("portal_designer.placeholders.requester_email"),
							"value": "{{user_info.email}}"
					},
					{
							"name": intl.t("portal_designer.placeholders.requester_phone_number"),
							"value": "{{user_info.mobile}}"
					},
					{
							"name": intl.t("portal_designer.placeholders.requester_address"),
							"value": "{{user_info.address}}"
					},
					{
							"name": intl.t("portal_designer.placeholders.requester_location"),
							"value": "{{user_info.location_name}}"
					}
			]
	},
	{
			"category": intl.t("portal_designer.placeholders.helpdesk"),
			"placeholders": [
					{
							"name": intl.t("portal_designer.placeholders.helpdesk_name"),
							"value": "{{portal.name}}"
					},
					{
							"name": intl.t("portal_designer.placeholders.helpdesk_currency"),
							"value": "{{portal.currency}}"
					},
					{
							"name": intl.t("portal_designer.placeholders.helpdesk_contact_info"),
							"value": "{{portal.contact_info}}"
					}
			]
	}
]);

export default PLACEHOLDERS_LIST;

const PLACEHOLDERS_LIST = intl => ({
	"portal-home": [
			{
					"category": intl.t("portal_designer.placeholders.cards"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.title"),
									"value": "{{title}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.content"),
									"value": "{{content}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.image_url"),
									"value": "{{img}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.url"),
									"value": "{{url}}"
							}
					]
			},
			{
					"category": intl.t("portal_designer.placeholders.announcement"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.title"),
									"value": "{{title}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.created_at"),
									"value": "{{created_at}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.planned_start_date"),
									"value": "{{planned_start_date}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.user_name"),
									"value": "{{user.name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.avatar_url"),
									"value": "{{user.avatar_url}}"
							}
					]
			}
	],
	"announcements-home": [
			{
					"category": intl.t("portal_designer.placeholders.announcements"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.announcement_id"),
									"value": "{{id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.title"),
									"value": "{{title}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.created_at"),
									"value": "{{create_at}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.planned_start_date"),
									"value": "{{planned_start_date}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.user_name"),
									"value": "{{user.name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.avatar_url"),
									"value": "{{user.avatar_url}}"
							}
					]
			}
	],
	"announcement-view": [
			{
					"category": intl.t("portal_designer.placeholders.announcement"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.announcement_id"),
									"value": "{{id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.title"),
									"value": "{{title}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.created_at"),
									"value": "{{create_at}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.planned_start_date"),
									"value": "{{planned_start_date}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.user_name"),
									"value": "{{user.name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.avatar_url"),
									"value": "{{user.avatar_url}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.description"),
									"value": "{{description}}"
							}
					]
			}
	],
	"solutions-home": [
			{
					"category": intl.t("portal_designer.placeholders.categories"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.category_id"),
									"value": "{{id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.name"),
									"value": "{{name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.folders_count"),
									"value": "{{folders_count}}"
							}
					]
			}
	],
	"solution-category": [
			{
					"category": intl.t("portal_designer.placeholders.folders"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.folder_id"),
									"value": "{{id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.name"),
									"value": "{{name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.articles"),
									"value": "{{articles}}"
							}
					]
			},
			{
					"category": intl.t("portal_designer.placeholders.articles"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.article_id"),
									"value": "{{id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.title"),
									"value": "{{title}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.external_url"),
									"value": "{{external_url}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.description"),
									"value": "{{description}}"
							}
					]
			}
	],
	"articles-list": [
			{
					"category": intl.t("portal_designer.placeholders.article_list"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.article_id"),
									"value": "{{id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.title"),
									"value": "{{title}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.external_url"),
									"value": "{{external_url}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.description"),
									"value": "{{description}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.modified_at"),
									"value": "{{modified_at}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.other_folders"),
									"value": "{{other_folders}}"
							}
					]
			},
			{
					"category": intl.t("portal_designer.placeholders.other_folders"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.folder_id"),
									"value": "{{id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.name"),
									"value": "{{name}}"
							}
					]
			}
	],
	"article-view": [
			{
					"category": intl.t("portal_designer.placeholders.article_view"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.article_id"),
									"value": "{{id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.title"),
									"value": "{{title}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.modified_at"),
									"value": "{{modified_at}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.description"),
									"value": "{{description}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.modified_at"),
									"value": "{{modified_at}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.category_id"),
									"value": "{{category.id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.category_name"),
									"value": "{{category.name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.folder_id"),
									"value": "{{folder.id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.folder_name"),
									"value": "{{folder.name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.voted_by_user"),
									"value": "{{voted_by_user}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.attachements"),
									"value": "{{attachments}}"
							}
					]
			}
	],
	"ticket-details": [
			{
					"category": intl.t("portal_designer.placeholders.ticket_details"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.display_id"),
									"value": "{{ticket.human_display_id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.subject"),
									"value": "{{ticket.subject}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.status"),
									"value": "{{ticket.status}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.status_name"),
									"value": "{{ticket.status_name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.cc_emails"),
									"value": "{{ticket.cc_emails}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.ticket_type"),
									"value": "{{ticket.ticket_type}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.source_name"),
									"value": "{{ticket.source_name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.created_at"),
									"value": "{{ticket.created_at}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.status_updated_at"),
									"value": "{{ticket.status_updated_at}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.closed_at"),
									"value": "{{ticket.closed_at}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.description_html"),
									"value": "{{ticket.description_html}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.requested_catalog_items"),
									"value": "{{ticket.requested_catalog_items}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.requester_avatar"),
									"value": "{{ticket.requester_avatar}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.requester_id"),
									"value": "{{ticket.requester_id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.requester_name"),
									"value": "{{ticket.requester_name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.requester_status_name"),
									"value": "{{ticket.requester_status_name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.responder_avatar"),
									"value": "{{ticket.responder_avatar}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.responder_id"),
									"value": "{{ticket.responder_id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.responder_name"),
									"value": "{{ticket.responder_name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.responder_title"),
									"value": "{{ticket.responder_title}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.associated_assets"),
									"value": "{{ticket.associated_assets}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.attachements"),
									"value": "{{ticket.attachments}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.cloud_attachments"),
									"value": "{{ticket.cloud_files}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.notes"),
									"value": "{{ticket.notes}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.notes_count"),
									"value": "{{ticket.notes_count}}"
							}
					]
			},
			{
					"category": intl.t("portal_designer.placeholders.requested__catalog_items"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.item_id"),
									"value": "{{item_id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.name"),
									"value": "{{name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.short_description"),
									"value": "{{short_description}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.description"),
									"value": "{{description}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.cost"),
									"value": "{{cost}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.delivery_time"),
									"value": "{{delivery_time}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.quantity"),
									"value": "{{quantity}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.location"),
									"value": "{{location}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.stage"),
									"value": "{{stage}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.loaned"),
									"value": "{{loaned}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.from_date"),
									"value": "{{from_date}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.to_date"),
									"value": "{{to_date}}"
							}
					]
			},
			{
					"category": intl.t("portal_designer.placeholders.attachments"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.attachment_id"),
									"value": "{{id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.content_file_name"),
									"value": "{{content_file_name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.content_type"),
									"value": "{{content_content_type}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.content_file_size"),
									"value": "{{content_file_size}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.url"),
									"value": "{{attachment_path}}"
							}
					]
			},
			{
					"category": intl.t("portal_designer.placeholders.associated_asstes"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.asset_id"),
									"value": "{{display_id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.name"),
									"value": "{{name}}"
							}
					]
			}
	],
	"tickets-list": [
			{
					"category": intl.t("portal_designer.placeholders.ticket_details"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.subject"),
									"value": "{{subject}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.display_id"),
									"value": "{{human_display_id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.id"),
									"value": "{{display_id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.created_at"),
									"value": "{{created_at}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.responder_id"),
									"value": "{{responder_id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.responder_name"),
									"value": "{{responder_name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.status_id"),
									"value": "{{status.id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.status_name"),
									"value": "{{status.name}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.source_id"),
									"value": "{{source.id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.source_name"),
									"value": "{{source.name}}"
							}
					]
			}
	],
	"pending-approvals": [
			{
					"category": intl.t("portal_designer.placeholders.pending_approvals"),
					"placeholders": [
							{
									"name": intl.t("portal_designer.placeholders.subject"),
									"value": "{{approvable.subject}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.display_id"),
									"value": "{{approvable.human_display_id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.type"),
									"value": "{{approvable.type}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.url"),
									"value": "{{approval_url}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.status"),
									"value": "{{approval_status}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.source_id"),
									"value": "{{source.id}}"
							},
							{
									"name": intl.t("portal_designer.placeholders.source_name"),
									"value": "{{approvable.source_name}}"
							}
					]
			}
	]
});

export default PLACEHOLDERS_LIST;

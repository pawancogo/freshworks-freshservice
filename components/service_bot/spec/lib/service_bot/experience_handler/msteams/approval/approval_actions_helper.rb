# frozen_string_literal: true
module ApprovalActionsHelper
  def open_approval_form_payload(approval_id: nil, approval_action: 'approval_approve')
    {
      "event": "INTERACTION",
      "app_users": [
        {
          "profile": {
            "profile_unique_id": User.current.email,
            "external_user_id": "347866a8-d4d2-456e-aad8-e9307aab3911"
          },
          "user_id": User.current.id
        }
      ],
      "client": {
        "account_id": Account.current.id,
        "channel_id": 7839866231326594000,
        "organisation_id": "460372376810632643"
      },
      "channel_type": "MS_TEAMS",
      "action_block": {
        "payload_type": "task/fetch",
        "scope": "personal",
        "action_id": "invoke",
        "payload": {
          "name": "task/fetch",
          "type": "invoke",
          "timestamp": "2022-09-15T13:53:53.587Z",
          "localTimestamp": "2022-09-15T13:53:53.587Z",
          "id": "f:f4919429-8ef4-0206-f9f6-003a623e0d56",
          "channelId": "msteams",
          "serviceUrl": "https:t/amer/",
          "from": {
            "id": "29:1DDD3oaWFZJLLOvYtzbdYRikno3uNfGeVotQknp4MsvampFX49PFdi1vpoDoknyfnm4t1uotz_rQ",
            "name": "Rehaan Haider",
            "aadObjectId": "347866a8-d4d2-456e-aad8-e9307aab3911"
          },
          "conversation": {
            "conversationType": "personal",
            "tenantId": "4cb163b7-14fb-4f5b-87ae-24f591fc895d",
            "id": "sample"
          },
          "recipient": {
            "id": "125",
            "name": "Freshttl Bot"
          },
          "entities": [
            {
              "locale": "en-US",
              "country": "US",
              "platform": "Mac",
              "timezone": "Asia/Calcutta",
              "type": "clientInfo"
            }
          ],
          "channelData": {
            "tenant": {
              "id": "4cb163b7-14fb-4f5b-87ae-24f591fc895d"
            },
            "source": {
              "name": "compose"
            },
            "legacy": {
              "replyToId": "sample"
            }
          },
          "replyToId": "1663249505178",
          "value": {
            "data": {
              "action_id": "FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_FORM_IN_DM",
              "type": "task/fetch",
              "approval_id": approval_id,
              "approval_action": approval_action
            },
            "context": {
              "theme": "default"
            }
          },
          "locale": "en-US",
          "localTimezone": "Asia/Calcutta",
          "rawTimestamp": "2022-09-15T13:53:53.587Z",
          "rawLocalTimestamp": "2022-09-15T19:23:53.587+05:30",
          "callerId": "urn"
        }
      },
      "received_at": 1663250035080,
      "request_id": "d69eb950-34fd-11ed-9a5c-dd921dd5237e",
      "version": "channel",
      "id": "msteams"
    }.with_indifferent_access
  end

  def create_approval_for_helpdesk_ticket(approval_status: nil)
    ticket = create_ticket({ requester_id: User.current.id, status: 5 }, create_group(@account, { name: 'Support' }))
    create_service_request_approval(approvable: ticket, member_id: User.current.id, status: approval_status)
  end

  def create_approval_for_itil_change(delegatee: @agent)
    requester = add_new_user(@account).id
    change = create_change({ requester_id: requester })
    create_approval(approvable: change,
                    member_id: requester, delegatee_id: delegatee.id, approval_status: 2)
  end

  def approval_action_payload(action_id: nil, approval_id: nil, remark: nil)
    {
      "event": "INTERACTION",
      "app_users": [
        {
          "profile": {
            "profile_unique_id": User.current.email,
            "external_user_id": "347866a8-d4d2-456e-aad8-e9307aab3911"
          },
          "user_id": User.current.id
        }
      ],
      "client": {
        "account_id": Account.current.id,
        "channel_id": 7839866231326594000,
        "organisation_id": "460372376810632643"
      },
      "channel_type": "MS_TEAMS",
      "action_block": {
        "payload_type": "task/fetch",
        "scope": "personal",
        "action_id": "invoke",
        "payload": {
          "name": "task/fetch",
          "type": "invoke",
          "timestamp": "2022-09-15T13:53:53.587Z",
          "localTimestamp": "2022-09-15T13:53:53.587Z",
          "id": "f:f4919429-8ef4-0206-f9f6-003a623e0d56",
          "channelId": "msteams",
          "serviceUrl": "https:t/amer/",
          "from": {
            "id": "29:1DDD3oaWFZJLLOvYtzbdYRikno3uNfGeVotQknp4MsvampFX49PFdi1vpoDoknyfnm4t1uotz_rQ",
            "name": "Rehaan Haider",
            "aadObjectId": "347866a8-d4d2-456e-aad8-e9307aab3911"
          },
          "conversation": {
            "conversationType": "personal",
            "tenantId": "4cb163b7-14fb-4f5b-87ae-24f591fc895d",
            "id": "dmwMU4QfRUbZ8_y0fmfTWFuPcn84wYZSVPCctfMYSNnumqFNg5-PPqtB8fqK7cSo9qPYwB-zFoxijpAUo2BYszgw59XDbme16zaEfd78wxVTKnM6Ah03STDiBIUy"
          },
          "recipient": {
            "id": "125",
            "name": "Freshttl Bot"
          },
          "entities": [
            {
              "locale": "en-US",
              "country": "US",
              "platform": "Mac",
              "timezone": "Asia/Calcutta",
              "type": "clientInfo"
            }
          ],
          "channelData": {
            "tenant": {
              "id": "4cb163b7-14fb-4f5b-87ae-24f591fc895d"
            },
            "source": {
              "name": "compose"
            },
            "legacy": {
              "replyToId": "vbotxVeEixU1XsCsBUiNADD2NGC3Y3imBGNZAY1U4no"
            }
          },
          "replyToId": "1663249505178",
          "value": {
            "data": {
              "action_id": action_id,
              "type": "task/fetch",
              "approval_id": approval_id,
              "rejected_remark": remark
            },
            "context": {
              "theme": "default"
            }
          },
          "locale": "en-US",
          "localTimezone": "Asia/Calcutta",
          "rawTimestamp": "2022-09-15T13:53:53.587Z",
          "rawLocalTimestamp": "2022-09-15T19:23:53.587+05:30",
          "callerId": "urn"
        }
      },
      "received_at": 1663250035080,
      "request_id": "d69eb950-34fd-11ed-9a5c-dd921dd5237e",
      "version": "channel",
      "id": "slack"
    }.with_indifferent_access
  end

  def expected_payload(params:, width: nil)
    {
      "type": "task",
      "view": {
        "task": {
          "value": {
            "title": nil,
            "height": nil,
            "width": width,
            "card": {
              "contentType": "application/vnd.microsoft.card.adaptive",
              "content": send(params[:response_type], params)
            }
          },
          "type": "continue"
        },
        "responseType": "task"
      }
    }
  end

  def expected_update_card_payload(params:)
    {
      "type": "AdaptiveCardUpdate",
      "viewId": "1663249505178",
      "view": {
        "cards": [send(params[:response_type], params)]
      }
    }
  end

  def error_card_response(params)
    { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "You do not have access to this approval.", "weight" => "Bolder", "wrap" => true }] }, { "type" => "Container", "items" => [{"columns" => [{"items" => [{"actions" => [{"data" => {"action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP", "msteams" => {"type" => "task/fetch"}}, "title" => "Close", "type" => "Action.Submit"}], "horizontalAlignment" => "Left", "type" => "ActionSet"}], "type" => "Column", "width" => "auto"}], "type" => "ColumnSet"}] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } }
  end

  def archived_approval_error_card_response(params)
    { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket], "weight" => "Bolder", "wrap" => true }] }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Close", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP" } }] }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } }
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  def completed_approval_response_payload(params)
    approval = params[:approval]
    jwt_token = 'sample_token'
    { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "separator" => true, "items" => [{ "type" => "TextBlock", "text" => "**#{approval.user&.first_name&.strip}** has submitted a request for your approval", "wrap" => true, "horizontalAlignment" => "Left", "separator" => true, "spacing" => "None"}], "style" => "emphasis", "bleed" => true }, { "type" => "Container", "items" => [{ "type" => "Container", "spacing" => "ExtraLarge", "separator" => true, "style" => "default", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "[[##{approval.approvable.human_display_id}]](https://localhost.freshgenie.com/public/approvals/token?value=#{jwt_token})", "size" => "Large", "weight" => "Bolder", "wrap" => true }, { "type" => "TextBlock", "text" => "#{approval.approvable.subject}", "size" => "Medium", "weight" => "Bolder", "maxLines" => 2 }, { "type" => "TextBlock", "text" => "#{approval.approvable.description&.truncate(200)}", "wrap" => true }], "verticalContentAlignment" => "Center" }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Priority" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => " **#{approval.approvable.priority_name}**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Status" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.approvable.status_name}**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Approval Requested By" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.user&.name&.strip}**" }] }] }, { "type" => "Container", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Request for" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.approvable.requested_for_user&.name&.strip}**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Total Cost" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{Account.current&.currency_symbol} #{'%.2f' % (approval.approvable.total_cost || 0)}**" }] }] }] }] }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Reply to ticket", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_DM", "ticket_id" => approval.approvable.display_id, "approval_id" => approval.id, "approvable_type" => "Helpdesk::Ticket" } }, { "type" => "Action.Submit", "title" => "Approval status", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_STATUS_FORM_IN_DM", "ticket_id" => approval.approvable.display_id, "approval_id" => approval.id, "approvable_type" => "Helpdesk::Ticket" } }] }] }, { "type" => "Container", "separator" => true, "bleed" => true, "spacing" => "Medium", "verticalContentAlignment" => "Center", "items" => [{ "type" => "TextBlock", "text" => "Approval for **[##{approval.approvable.human_display_id}]** was **rejected** already", "separator" => true, "wrap" => true, "maxLines" => 2 }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } }
  end

  def approval_action_success_response_payload(params)
    approval = params[:approval]
    jwt_token = 'sample_token'
    { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "separator" => true, "items" => [{ "type" => "TextBlock", "text" => "**#{approval.user&.first_name&.strip}** has submitted a request for your approval", "wrap" => true, "horizontalAlignment" => "Left", "separator" => true, "spacing" => "None" }], "style" => "emphasis", "bleed" => true }, { "type" => "Container", "items" => [{ "type" => "Container", "spacing" => "ExtraLarge", "separator" => true, "style" => "default", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "[[##{approval.approvable.human_display_id}]](https://localhost.freshgenie.com/public/approvals/token?value=#{jwt_token})", "size" => "Large", "weight" => "Bolder", "wrap" => true }, { "type" => "TextBlock", "text" => "#{approval.approvable.subject}", "size" => "Medium", "weight" => "Bolder", "maxLines" => 2 }, { "type" => "TextBlock", "text" => "#{approval.approvable.description&.truncate(200)}", "wrap" => true }], "verticalContentAlignment" => "Center" }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Priority" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => " **#{approval.approvable.priority_name}**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Status" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.approvable.status_name}**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Approval Requested By" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.user&.name&.strip}**" }] }] }, { "type" => "Container", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Request for" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.approvable.requested_for_user&.name&.strip}**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Total Cost" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{Account.current&.currency_symbol} #{'%.2f' % (approval.approvable.total_cost || 0)}**" }] }] }] }] }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Reply to ticket", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_DM", "ticket_id" => approval.approvable.display_id, "approval_id" => approval.id, "approvable_type" => "Helpdesk::Ticket" } }, { "type" => "Action.Submit", "title" => "Approval status", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_STATUS_FORM_IN_DM", "ticket_id" => approval.approvable.display_id, "approval_id" => approval.id, "approvable_type" => "Helpdesk::Ticket" } }] }] }, { "type" => "Container", "separator" => true, "bleed" => true, "spacing" => "Medium", "verticalContentAlignment" => "Center", "items" => [{ "type" => "TextBlock", "text" => "✅ You have **approved** the request **[##{approval.approvable.human_display_id}]** ", "separator" => true, "wrap" => true, "maxLines" => 2 }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } }
  end

  def context_enhancement_approval_action_success_response_payload(params)
    approval = params[:approval]
    { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "separator" => true, "items" => [{ "type" => "TextBlock", "text" => "**#{approval.user&.first_name&.strip}** has submitted a request for your approval", "wrap" => true, "horizontalAlignment" => "Left", "separator" => true, "spacing" => "None" }], "style" => "emphasis", "bleed" => true }, { "type" => "Container", "items" => [{ "type" => "Container", "spacing" => "ExtraLarge", "separator" => true, "style" => "default", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "[[##{approval.approvable.human_display_id}]](#{approval.public_url})", "size" => "Large", "weight" => "Bolder", "wrap" => true }, { "type" => "TextBlock", "text" => "#{approval.approvable.subject}", "size" => "Large", "weight" => "Bolder", "maxLines" => 2, "wrap" => true }, { "type" => "TextBlock", "text" => "#{approval.approvable.description.truncate(200)}", "wrap" => true }], "verticalContentAlignment" => "Center" }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "🕹 Status", "weight" => "default", "wrap" => true }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "#{approval.approvable.status_name}", "weight" => "bolder", "wrap" => true }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "⏳ Priority", "weight" => "default", "wrap" => true }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Low", "weight" => "bolder", "wrap" => true }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "💰 Total Cost", "weight" => "default", "wrap" => true }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "$ 0.00", "weight" => "bolder", "wrap" => true }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "👤 Approval Requested By", "weight" => "default", "wrap" => true }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "#{approval.user&.name&.strip}", "weight" => "bolder", "wrap" => true }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "👥 Request for", "weight" => "default", "wrap" => true }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "#{approval.approvable.requested_for_user&.name&.strip}", "weight" => "bolder", "wrap" => true }] }] }, { "type" => "Container", "items" => [] }] }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Reply to ticket", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_DM", "ticket_id" => approval.approvable.display_id, "approval_id" => approval.id, "approvable_type" => "Helpdesk::Ticket" } }, { "type" => "Action.Submit", "title" => "Approval status", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_STATUS_FORM_IN_DM", "ticket_id" => approval.approvable.display_id, "approval_id" => approval.id, "approvable_type" => "Helpdesk::Ticket" } }] }] }, { "type" => "Container", "separator" => true, "bleed" => true, "spacing" => "Medium", "verticalContentAlignment" => "Center", "items" => [{ "type" => "TextBlock", "text" => "✅ You have **approved** the request **[##{approval.approvable.human_display_id}]** ", "separator" => true, "wrap" => true, "maxLines" => 2 }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } }
  end

  def approval_action_success_response_change_ticket(params)
    approval = params[:approval]
    jwt_token = 'sample_token'
    { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "separator" => true, "items" => [{ "type" => "TextBlock", "text" => "**#{approval.user&.first_name&.strip}** has submitted a request for your approval", "wrap" => true, "horizontalAlignment" => "Left", "separator" => true, "spacing" => "None" }], "style" => "emphasis", "bleed" => true }, { "type" => "Container", "items" => [{ "type" => "Container", "spacing" => "ExtraLarge", "separator" => true, "style" => "default", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "[[##{approval.approvable.human_display_id}]](https://localhost.freshgenie.com/public/approvals/token?value=#{jwt_token})", "size" => "Large", "weight" => "Bolder", "wrap" => true }, { "type" => "TextBlock", "text" => "#{approval.approvable.subject}", "size" => "Medium", "weight" => "Bolder", "maxLines" => 2 }, { "type" => "TextBlock", "text" => "#{approval.approvable.description&.truncate(200)}", "wrap" => true }], "verticalContentAlignment" => "Center" }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Priority" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => " **#{approval.approvable.priority_name}**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Status" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.approvable.status_name}**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Approval Requested By" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.user&.name&.strip}**" }] }] }, { "type" => "Container", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Impact" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**Low**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Change Requester" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.approvable.requester&.name&.strip}**" }] }] }] }] }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Reply to ticket", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_CHANGE_CONVERSATION_FORM_IN_DM", "ticket_id" => approval.approvable.display_id, "approval_id" => approval.id, "approvable_type" => approval.approvable_type } }, { "type" => "Action.Submit", "title" => "Approval status", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_STATUS_FORM_IN_DM", "ticket_id" => approval.approvable.display_id, "approval_id" => approval.id, "approvable_type" => approval.approvable_type } }] }] }, { "type" => "Container", "separator" => true, "bleed" => true, "spacing" => "Medium", "verticalContentAlignment" => "Center", "items" => [{ "type" => "TextBlock", "text" => "✅ You have **approved** the request **[##{approval.approvable.human_display_id}]** ", "separator" => true, "wrap" => true, "maxLines" => 2 }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } }
  end

  def approval_action_success_response_change_ticket_for_requester(params)
    approval = params[:approval]
    jwt_token = 'sample_token'
    { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "separator" => true, "items" => [{ "type" => "TextBlock", "text" => "**#{approval.user&.first_name&.strip}** has submitted a request for your approval", "wrap" => true, "horizontalAlignment" => "Left", "separator" => true, "spacing" => "None" }], "style" => "emphasis", "bleed" => true }, { "type" => "Container", "items" => [{ "type" => "Container", "spacing" => "ExtraLarge", "separator" => true, "style" => "default", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "[[##{approval.approvable.human_display_id}]](https://localhost.freshgenie.com/public/approvals/token?value=#{jwt_token})", "size" => "Large", "weight" => "Bolder", "wrap" => true }, { "type" => "TextBlock", "text" => "#{approval.approvable.subject}", "size" => "Medium", "weight" => "Bolder", "maxLines" => 2 }, { "type" => "TextBlock", "text" => "#{approval.approvable.description&.truncate(200)}", "wrap" => true }], "verticalContentAlignment" => "Center" }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Priority" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => " **#{approval.approvable.priority_name}**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Status" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.approvable.status_name}**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Approval Requested By" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.user&.name&.strip}**" }] }] }, { "type" => "Container", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Impact" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**Low**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Change Requester" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.approvable.requester&.name&.strip}**" }] }] }] }] }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Approval status", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_STATUS_FORM_IN_DM", "ticket_id" => approval.approvable.display_id, "approval_id" => approval.id, "approvable_type" => approval.approvable_type } }] }] }, { "type" => "Container", "separator" => true, "bleed" => true, "spacing" => "Medium", "verticalContentAlignment" => "Center", "items" => [{ "type" => "TextBlock", "text" => "✅ You have **approved** the request **[##{approval.approvable.human_display_id}]** ", "separator" => true, "wrap" => true, "maxLines" => 2 }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } }
  end

  def open_approve_form_response(params)
    approval = params[:approval]
    jwt_token = create_test_jwt_token(approval)
    { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Approve request", "weight" => "Bolder", "size" => "Large", "spacing" => "ExtraLarge", "height" => "stretch" }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "Container", "spacing" => "None", "separator" => true, "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "[[##{approval.approvable.human_display_id}]](https://localhost.freshgenie.com/public/approvals/token?value=#{jwt_token})", "size" => "Large", "weight" => "Bolder", "wrap" => true }, { "type" => "TextBlock", "text" => "#{approval.approvable.subject}", "size" => "Medium", "weight" => "Bolder", "maxLines" => 2 }], "verticalContentAlignment" => "Center", "width" => "stretch" }] }] }], "minHeight" => "3px" }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "TextBlock", "text" => "Remarks (Optional)", "wrap" => true }, { "type" => "Input.Text", "id" => "approved_remark", "isMultiline" => true, "placeholder" => "Add your remarks" }] }, { "type" => "Container", "spacing" => "Medium", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Submit", "data" => { "msteams" => { "type" => "task/fetch" }, "approval_id" => approval.id, "replyToId" => 1663249505178, "action_id" => "FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM" } }, { "type" => "Action.Submit", "title" => "Cancel", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP" } }] }] }] }
  end

  def open_reject_form_response(params)
    approval = params[:approval]
    jwt_token = create_test_jwt_token(approval)
    { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Reject request", "weight" => "Bolder", "size" => "Large", "spacing" => "ExtraLarge", "height" => "stretch" }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "Container", "spacing" => "None", "separator" => true, "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "[[##{approval.approvable.human_display_id}]](https://localhost.freshgenie.com/public/approvals/token?value=#{jwt_token})", "size" => "Large", "weight" => "Bolder", "wrap" => true }, { "type" => "TextBlock", "text" => "#{approval.approvable.subject}", "size" => "Medium", "weight" => "Bolder", "maxLines" => 2 }], "verticalContentAlignment" => "Center", "width" => "stretch" }] }] }], "minHeight" => "3px" }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "TextBlock", "text" => "Remarks (Mandatory)", "wrap" => true }, { "type" => "Input.Text", "id" => "rejected_remark", "isMultiline" => true, "placeholder" => "Add your remarks" }] }, { "type" => "Container", "spacing" => "Medium", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Submit", "data" => { "msteams" => { "type" => "task/fetch" }, "approval_id" => approval.id, "action_id" => "FS_SERVICE_BOT_MSTEAMS_APPROVAL_REJECT_IN_DM", "replyToId" => 1663249505178 } }, { "type" => "Action.Submit", "title" => "Cancel", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP" } }] }] }] }
  end

  def open_reject_form_response_with_error(params)
    approval = params[:approval]
    jwt_token = create_test_jwt_token(approval)
    { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Reject request", "weight" => "Bolder", "size" => "Large", "spacing" => "ExtraLarge", "height" => "stretch" }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "Container", "spacing" => "None", "separator" => true, "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "[[##{approval.approvable.human_display_id}]](https://localhost.freshgenie.com/public/approvals/token?value=#{jwt_token})", "size" => "Large", "weight" => "Bolder", "wrap" => true }, { "type" => "TextBlock", "text" => "#{approval.approvable.subject}", "size" => "Medium", "weight" => "Bolder", "maxLines" => 2 }], "verticalContentAlignment" => "Center", "width" => "stretch" }] }] }], "minHeight" => "3px" }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "TextBlock", "text" => "Remarks (Mandatory)", "wrap" => true }, { "type" => "Input.Text", "id" => "rejected_remark", "isMultiline" => true, "placeholder" => "Add your remarks" }, { "type" => "TextBlock", "text" => "Please add a reject comment to submit", "wrap" => true, "size" => "Small", "spacing" => "Small", "color" => "Attention" }] }, { "type" => "Container", "spacing" => "Medium", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Submit", "data" => { "msteams" => { "type" => "task/fetch" }, "approval_id" => approval.id, "action_id" => "FS_SERVICE_BOT_MSTEAMS_APPROVAL_REJECT_IN_DM", "replyToId" => 1663249505178 } }, { "type" => "Action.Submit", "title" => "Cancel", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP" } }] }] }] }
  end

  def create_test_jwt_token(current_approval)
    delegatee = !current_approval.delegatee_id.nil? && current_approval.delegatee_id.eql?(User.current&.id)
    current_approval.generate_jwt_token(delegatee)
  end

  def approval_completed_response(params)
    approval = params[:approval]
    { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Approve request", "weight" => "Bolder", "size" => "Large", "spacing" => "ExtraLarge", "height" => "stretch" }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "TextBlock", "text" => "**[##{approval.approvable.human_display_id}]** was **rejected** already" }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Close", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP" } }] }] }] }
  end

  def approval_already_cancelled_response(params)
    approval = params[:approval]
    { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Approve request", "weight" => "Bolder", "size" => "Large", "spacing" => "ExtraLarge", "height" => "stretch" }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "TextBlock", "text" => "**[##{approval.approvable.human_display_id}]** was **cancelled** already" }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Close", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP" } }] }] }] }
  end

  def save_action_failure_response(params)
    { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Sorry! 😪 I came across a minor glitch while processing your request. Could you please try again?", "weight" => "Bolder", "wrap" => true }] }, { "type" => "Container", "items" => [{"columns" => [{"items" => [{"actions" => [{"data" => {"action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP", "msteams" => {"type" => "task/fetch"}}, "title" => "Close", "type" => "Action.Submit"}], "horizontalAlignment" => "Left", "type" => "ActionSet"}], "type" => "Column", "width" => "auto"}], "type" => "ColumnSet"}] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } }
  end

  def action_success_response_payload(params)
    approval = params[:approval]
    jwt_token = 'sample_token'
    { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "separator" => true, "items" => [{ "type" => "TextBlock", "text" => "**#{approval.user&.first_name&.strip}** has submitted a request for your approval", "wrap" => true, "horizontalAlignment" => "Left", "separator" => true, "spacing" => "None" }], "style" => "emphasis", "bleed" => true }, { "type" => "Container", "items" => [{ "type" => "Container", "spacing" => "ExtraLarge", "separator" => true, "style" => "default", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "[[##{approval.approvable.human_display_id}]](https://localhost.freshgenie.com/public/approvals/token?value=#{jwt_token})", "size" => "Large", "weight" => "Bolder", "wrap" => true }, { "type" => "TextBlock", "text" => "#{approval.approvable.subject}", "size" => "Medium", "weight" => "Bolder", "maxLines" => 2 }, { "type" => "TextBlock", "text" => "#{approval.approvable.description&.truncate(200)}", "wrap" => true }], "verticalContentAlignment" => "Center" }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Priority" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => " **#{approval.approvable.priority_name}**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Status" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.approvable.status_name}**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Approval Requested By" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.user&.name&.strip}**" }] }] }, { "type" => "Container", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Request for" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{approval.approvable.requested_for_user&.name&.strip}**" }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "Total Cost" }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "**#{Account.current&.currency_symbol} #{'%.2f' % (approval.approvable.total_cost || 0)}**" }] }] }] }] }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Reply to ticket", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_DM", "ticket_id" => approval.approvable.display_id, "approval_id" => approval.id, "approvable_type" => "Helpdesk::Ticket" } }, { "type" => "Action.Submit", "title" => "Approval status", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_STATUS_FORM_IN_DM", "ticket_id" => approval.approvable.display_id, "approval_id" => approval.id, "approvable_type" => "Helpdesk::Ticket" } }] }] }, { "type" => "Container", "separator" => true, "bleed" => true, "spacing" => "Medium", "verticalContentAlignment" => "Center", "items" => [{ "type" => "TextBlock", "text" => "✅ You have **approved** the request **[##{approval.approvable.human_display_id}]** ", "separator" => true, "wrap" => true, "maxLines" => 2 }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } }
  end

  def open_approve_form_in_german(params)
    approval = params[:approval]
    jwt_token = create_test_jwt_token(approval)
    { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Anfrage genehmigen", "weight" => "Bolder", "size" => "Large", "spacing" => "ExtraLarge", "height" => "stretch" }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "Container", "spacing" => "None", "separator" => true, "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "[[##{approval.approvable.human_display_id}]](https://localhost.freshgenie.com/public/approvals/token?value=#{jwt_token})", "size" => "Large", "weight" => "Bolder", "wrap" => true }, { "type" => "TextBlock", "text" => "#{approval.approvable.subject}", "size" => "Medium", "weight" => "Bolder", "maxLines" => 2 }], "verticalContentAlignment" => "Center", "width" => "stretch" }] }] }], "minHeight" => "3px" }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "TextBlock", "text" => "Bemerkungen (Optional)", "wrap" => true }, { "type" => "Input.Text", "id" => "approved_remark", "isMultiline" => true, "placeholder" => "Fügen Sie Ihre Bemerkungen hinzu" }] }, { "type" => "Container", "spacing" => "Medium", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Senden", "data" => { "msteams" => { "type" => "task/fetch" }, "approval_id" => approval.id, "replyToId" => 1663249505178, "action_id" => "FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM" } }, { "type" => "Action.Submit", "title" => "Abbrechen", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP" } }] }] }] }
  end

  def open_reject_form_in_german(params)
    approval = params[:approval]
    jwt_token = create_test_jwt_token(approval)
    { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Anfrage ablehnen", "weight" => "Bolder", "size" => "Large", "spacing" => "ExtraLarge", "height" => "stretch" }] }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "Container", "spacing" => "None", "separator" => true, "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "[[##{approval.approvable.human_display_id}]](https://localhost.freshgenie.com/public/approvals/token?value=#{jwt_token})", "size" => "Large", "weight" => "Bolder", "wrap" => true }, { "type" => "TextBlock", "text" => "#{approval.approvable.subject}", "size" => "Medium", "weight" => "Bolder", "maxLines" => 2 }], "verticalContentAlignment" => "Center", "width" => "stretch" }] }] }], "minHeight" => "3px" }, { "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "TextBlock", "text" => "Bemerkungen (Pflichtfeld)", "wrap" => true }, { "type" => "Input.Text", "id" => "rejected_remark", "isMultiline" => true, "placeholder" => "Fügen Sie Ihre Bemerkungen hinzu" }] }, { "type" => "Container", "spacing" => "Medium", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Senden", "data" => { "msteams" => { "type" => "task/fetch" }, "approval_id" => approval.id, "replyToId" => 1663249505178, "action_id" => "FS_SERVICE_BOT_MSTEAMS_APPROVAL_REJECT_IN_DM" } }, { "type" => "Action.Submit", "title" => "Abbrechen", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP" } }] }] }] }
  end
end

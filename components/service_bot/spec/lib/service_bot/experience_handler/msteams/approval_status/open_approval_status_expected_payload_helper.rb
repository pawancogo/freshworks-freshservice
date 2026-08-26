# frozen_string_literal: true
module OpenApprovalStatusExpectedPayloadHelper
  def expected_payload(params:)
    {
      "type": "task",
      "view": {
        "task": {
          "value": {
            "title": nil,
            "height": nil,
            "width": params[:width],
            "card": {
              "contentType": "application/vnd.microsoft.card.adaptive",
              "content": params[:payload_type] ? send("#{params[:payload_type]}_body", params) : send("default_body", params)
            }
          },
          "type": "continue"
        },
        "responseType": "task"
      }
    }
  end

  def default_body(params)
    { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Approval Status", "weight" => "bolder", "size" => "large", "spacing" => "extraLarge"}] }, { "type" => "Container", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "To be approved by : **#{params[:approval_type] || 'Everyone'}**", "horizontalAlignment" => "Left", "wrap" => true }] }] }, { "type" => "Container", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "verticalContentAlignment" => "Center", "horizontalAlignment" => "left", "width" => "28", "items" => [{ "type" => "TextBlock", "text" => "Approver", "wrap" => true, "size" => "Small", "color" => "Default", "isSubtle" => true }] }, { "type" => "Column", "verticalContentAlignment" => "Center", "horizontalAlignment" => "left", "items" => [{ "type" => "TextBlock", "text" => "Status", "wrap" => true, "size" => "Small", "isSubtle" => true }], "width" => "13" }, { "type" => "Column", "verticalContentAlignment" => "Center", "items" => [{ "type" => "TextBlock", "text" => "Remarks", "wrap" => true, "size" => "Small", "isSubtle" => true }], "width" => "60" }] }], "minHeight" => "10px", "verticalContentAlignment" => "Top" }] }, { "type" => "Container", "items" => [{ "type" => "ColumnSet", "separator" => true, "columns" => [{ "type" => "Column", "verticalContentAlignment" => "Center", "items" => [{ "type" => "TextBlock", "text" => "**#{User.current.name}** (you)", "wrap" => true }], "width" => "27" }, { "type" => "Column", "verticalContentAlignment" => "Center", "items" => [{ "type" => "Image", "url" => "https://assets.freshservice.com/service-bot-slack/Pending_label_2x.png", "altText" => "Status Not found", "width" => "70px" }], "width" => "14" }, { "type" => "Column", "verticalContentAlignment" => "Center", "items" => [{ "type" => "TextBlock", "text" => "#{params[:approval].latest_remark || '--'}", "wrap" => true }], "width" => "59" }] }], "separator" => true }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Close", "id" => "close_popup", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP" } }] }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2" }
  end

  def already_approved_rejected_body(params)
    { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Approval Status", "weight" => "bolder", "size" => "large", "spacing" => "extraLarge"}] }, { "type" => "Container", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "text" => "To be approved by : **Everyone**", "horizontalAlignment" => "Left", "wrap" => true }] }, { "type" => "Column", "width" => "stretch", "items" => [{ "type" => "TextBlock", "wrap" => true, "horizontalAlignment" => "Right", "text" => "#{params[:already_approved_rejected_msg]}", "fontType" => "Default", "color" => "Default", "isSubtle" => true }] }] }, { "type" => "Container", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "verticalContentAlignment" => "Center", "horizontalAlignment" => "left", "width" => "28", "items" => [{ "type" => "TextBlock", "text" => "Approver", "wrap" => true, "size" => "Small", "color" => "Default", "isSubtle" => true }] }, { "type" => "Column", "verticalContentAlignment" => "Center", "horizontalAlignment" => "left", "items" => [{ "type" => "TextBlock", "text" => "Status", "wrap" => true, "size" => "Small", "isSubtle" => true }], "width" => "13" }, { "type" => "Column", "verticalContentAlignment" => "Center", "items" => [{ "type" => "TextBlock", "text" => "Remarks", "wrap" => true, "size" => "Small", "isSubtle" => true }], "width" => "60" }] }], "minHeight" => "10px", "verticalContentAlignment" => "Top" }] }, { "type" => "Container", "items" => [{ "type" => "ColumnSet", "separator" => true, "columns" => [{ "type" => "Column", "verticalContentAlignment" => "Center", "items" => [{ "type" => "TextBlock", "text" => "**#{User.current.name}** (you)", "wrap" => true }], "width" => "27" }, { "type" => "Column", "verticalContentAlignment" => "Center", "items" => [{ "type" => "Image", "url" => "https://assets.freshservice.com/service-bot-slack/#{params[:approved_rejected_image]}_2x.png", "altText" => "Status Not found", "width" => "70px" }], "width" => "14" }, { "type" => "Column", "verticalContentAlignment" => "Center", "items" => [{ "type" => "TextBlock", "text" => "#{params[:approval].latest_remark}", "wrap" => true }], "width" => "59" }] }], "separator" => true }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Close", "id" => "close_popup", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP" } }] }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2" }
  end

  def approval_cancelled_body(params)
    { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "#{ I18n.t('answer_bot.templates.approval_completed_already', human_display_id: params[:human_display_id], status: 'cancelled')}", "weight" => "Bolder", "wrap" => true }] }, { "type" => "Container", "items" => [{"columns" => [{"items" => [{"actions" => [{"data" => {"action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP", "msteams" => {"type" => "task/fetch"}}, "title" => "Close", "type" => "Action.Submit"}], "horizontalAlignment" => "Left", "type" => "ActionSet"}], "type" => "Column", "width" => "auto"}], "type" => "ColumnSet"}] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } }
  end

  def invalid_ticket_body(params)
    { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "#{ I18n.t('answer_bot.templates.invalid_ticket')}", "weight" => "Bolder", "wrap" => true }] }, { "type" => "Container", "items" => [{"columns" => [{"items" => [{"actions" => [{"data" => {"action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP", "msteams" => {"type" => "task/fetch"}}, "title" => "Close", "type" => "Action.Submit"}], "horizontalAlignment" => "Left", "type" => "ActionSet"}], "type" => "Column", "width" => "auto"}], "type" => "ColumnSet"}] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } }
  end
end

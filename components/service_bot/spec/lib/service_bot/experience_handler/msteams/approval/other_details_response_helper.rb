# frozen_string_literal: true
module OtherDetailsResponseHelper
  def payload(approval: )
    {event:"INTERACTION", app_users:[{profile:{profile_unique_id:"sample@freshworks.com", external_user_id:"963fde72-bd75-40da-932e-9341306a31a5"}, user_id:1, email:"sample@freshworks.com"}], client:{account_id:1, channel_id:38357, organisation_id:"175165357525141537"}, channel_type:"MS_TEAMS", action_block:{payload_type:"task/fetch", scope:"personal", action_id:"invoke", payload:{name:"task/fetch", type:"invoke", timestamp:"2023-03-08T185842.523Z", localTimestamp:"2023-03-08T185842.523Z", id:"faab1e004-0e07-21b8-343e-d95ca87e72ba", channelId:"msteams", serviceUrl:"https//smba.trafficmanager.net/in/", from:{id:"291KGG56F6GTOby2GlWWqwcx2w55I2iVS3wivTqZMNvB604-cMCuerd1jbusJq9Y124DqUgJLg7IWw2yJpvolZg_w", name:"Surya Davinci", aadObjectId:"963fde72-bd75-40da-932e-9341306a31a5"}, conversation:{conversationType:"personal", tenantId:"206ffbd8-29e2-41a4-9a3b-224985ea9640", id:"a1-4UC_FpW3ZXnL8Ex9DGgkse_J8sYVtoXSslu3sbJXkCa4VwTn2t7Wbogul8lEdweJwXcoMDFf3aWA-csvyZce0lbTyf5mohhsko2rfgjoSmnNCFLi6sFeCWsye5fZpcr"}, recipient:{id:"3", name:"ServiceBot"}, entities:[{locale:"en-GB", country:"GB", platform:"Web", timezone:"Asia/Calcutta", type:"clientInfo"}], channelData:{tenant:{id:"206ffbd8-29e2-41a4-9a3b-224985ea9640"}, source:{name:"compose"}, legacy:{replyToId:"11_ZAvwpf8ux9VEXEfRhR2n5s7gBAmrfua6FGMGdnEnEI"}}, replyToId:"1678301915211", value:{data:{action_id:"FS_SERVICE_BOT_MSTEAMS_APPROVAL_OPEN_OTHER_DETAILS_MODAL", ticket_id:approval.approvable.id, approval_id:approval.id, type:"task/fetch"}, context:{theme:"default"}}, locale:"en-GB", localTimezone:"Asia/Calcutta", rawTimestamp:"2023-03-08T185842.523Z", rawLocalTimestamp:"2023-03-09T002842.523+0530", callerId:"urnbotframeworkazure"}}, received_at:1678301922875, request_id:"3edfe5c0-bde3-11ed-8c5c-d9e3e7ef17b1", version:"channel", id:"msteams"}
  end

  def expected_payload(params:)
    {
      type:"task",
      view:{
        task:{
          value:{
            title:"Other Details",
            height:"medium",
            width:"medium",
            card:{
              contentType:"application/vnd.microsoft.card.adaptive",
              content: {
                'type' => "AdaptiveCard",
                '$schema' => "http://adaptivecards.io/schemas/adaptive-card.json",
                'version' => "1.2",
                'body' => send("#{params[:response_type]}", params)
              }
            }
          },
          type:"continue"
        },
        responseType:"task"
      }
    }
  end

  def expected_response_with_attachments(params)
    approval = params[:approval]
    [{'type' => "Container", 'items' => [{'type' => "TextBlock", 'text' => "**#{approval.approvable.subject} - [[##{approval.approvable.human_display_id}]](#{approval.public_url})**", 'wrap' => true, 'size' => "Medium"}]}, {'type' => "Container", 'items' => [{ 'type' => "TextBlock", 'text' => "Attachments (1)", 'weight' => "bolder", 'wrap' => true}]}, { 'type' => "ColumnSet", 'columns' => [{'type' => "Column", 'width' => "stretch", 'items' => [{'type' => "TextBlock", 'text' => "[image.gif](https://sample.com/image.gif)", 'wrap' => true}]}]}]
  end

  def expected_response_with_pagination(params)
    approval = params[:approval]
    [{"type" => "Container", "items" => [{"type" => "TextBlock", "text" => "**#{approval.approvable.subject} - [[##{approval.approvable.human_display_id}]](#{approval.public_url})**", "wrap" => true, "size" => "Medium"}]}, {"type" => "Container", "items" => [{"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "number", "weight" => "default", "wrap" => true}]}, {"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "123", "weight" => "bolder", "wrap" => true}]}]}, {"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "decimal", "weight" => "default", "wrap" => true}]}, {"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "123.45", "weight" => "bolder", "wrap" => true}]}]}], "minHeight" => "300px", "spacing" => "ExtraLarge"}, {"type" => "Container", "items" => [{"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "Showing 1 - 2 of 3", "wrap" => true}], "verticalContentAlignment" => "Center"}, {"type" => "Column", "width" => "stretch", "items" => [{"type" => "ColumnSet", "columns" => [{"type" => "Column", "items" => [{"type" => "ActionSet", "actions" => [{"type" => "Action.Submit", "title" => "Next", "data" => {"msteams" => {"type" => "task/fetch"}, "action_id" => "FS_SERVICE_BOT_MSTEAMS_APPROVAL_OPEN_OTHER_DETAILS_NEXT", "page_number" => "2", "approval_id" => "#{approval.id}"}}]}]}]}]}]}], "separator" => true}]
  end

  def expected_response_with_all_custom_fields(params)
    approval = params[:approval]
    item = params[:item]
    [{"type" => "Container", "items" => [{"type" => "TextBlock", "text" => "**#{approval.approvable.subject} - [[##{approval.approvable.human_display_id}]](#{approval.public_url})**", "wrap" => true, "size" => "Medium"}]}, {"type" => "Container", "items" => [{"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "#{custom_field(item, 'multi_select_dropdown').label}", "weight" => "default", "wrap" => true}]}, {"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "#{custom_field(item, 'multi_select_dropdown').choices.first.value}", "weight" => "bolder", "wrap" => true}]}]}, {"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "#{custom_field(item, 'date_time').label}", "weight" => "default", "wrap" => true}]}, {"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "07-03-2023", "weight" => "bolder", "wrap" => true}]}]}, {"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "#{custom_field(item, 'text').label}", "weight" => "default", "wrap" => true}]}, {"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "dummy text", "weight" => "bolder", "wrap" => true}]}]}, {"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "#{custom_field(item, 'decimal').label}", "weight" => "default", "wrap" => true}]}, {"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "123.45", "weight" => "bolder", "wrap" => true}]}]}, {"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "#{custom_field(item, 'paragraph').label}", "weight" => "default", "wrap" => true}]}, {"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "dummy paragraph", "weight" => "bolder", "wrap" => true}]}]}, {"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "#{custom_field(item, 'checkbox').label}", "weight" => "default", "wrap" => true}]}, {"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "Yes", "weight" => "bolder", "wrap" => true}]}]}], "minHeight" => "300px", "spacing" => "ExtraLarge"}]
  end

  def expected_response_with_attachments_and_custom_fields(params)
    approval = params[:approval]
    [{"type" => "Container", "items" => [{"type" => "TextBlock", "text" => "**#{approval.approvable.subject} - [[##{approval.approvable.human_display_id}]](#{approval.public_url})**", "wrap" => true, "size" => "Medium"}]}, {"type" => "Container", "items" => [{"type" => "TextBlock", "text" => "Attachments (1)", "weight" => "bolder", "wrap" => true}]}, {"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "[image.gif](https://sample.com/image.gif)", "wrap" => true}]}]}, {"type" => "Container", "items" => [{"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "number", "weight" => "default", "wrap" => true}]}, {"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "123", "weight" => "bolder", "wrap" => true}]}]}, {"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "decimal", "weight" => "default", "wrap" => true}]}, {"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "123.45", "weight" => "bolder", "wrap" => true}]}]}, {"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "checkbox", "weight" => "default", "wrap" => true}]}, {"type" => "Column", "width" => "stretch", "items" => [{"type" => "TextBlock", "text" => "Yes", "weight" => "bolder", "wrap" => true}]}]}], "separator" => true, "spacing" => "ExtraLarge", "minHeight" => "300px"}]
  end

  def custom_field(item, type)
    item.fields.select { |field| field.type_as_token == type }.first
  end
end

# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Msteams::TicketMoreDetails::GetMoreDetails
  include ServiceBot::ExperienceHandler::Msteams::PayloadHelper

  def initialize(params:)
    @account = Account.current
    @params = params
  end

  def call
    get_context
  end

  private

  def get_context
    Rails.logger.info(" get more details payload #{payload}")
    @context_item = @account.tickets.find_by(display_id: payload[:context_id])
    ticket_fields = {}.tap do |fields|
      fields[CustomTranslate.by_strategy('answer_bot.templates.workspace')] = @context_item.workspace_name if WorkspaceStrategies::Helpers::ServiceBot.fetch(:show_workspace?)
      fields['Priority'] = @context_item.priority_name
      fields['Status'] = @context_item.status_name
      fields['Due by'] = "#{@context_item.due_by.to_date.strftime('%a, %d %b %Y')} at #{@context_item.due_by.to_fs(:time)}"
      fields['Assignee'] = @context_item.responder_name
    end
    template_params = {
      ticket: @context_item,
      ticket_fields: ticket_fields,
      asset_url: AssetHelper.cdn_url("misc/logo.png"),
      title: 'More Details',
      height: 'medium',
      width: 'medium'
    }
    Rails.logger.info("Template params for more details action: #{template_params}")
    ServiceBot::Actions::MessagePayloadFactory.new(template_params: template_params, template: :ticket_collaboration_more_details).task_fetch_payload
  end
end

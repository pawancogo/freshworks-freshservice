# frozen_string_literal: true
class Workspace::EnableTicketTypeChoices
  def initialize(workspace, selected_request_type)
    @account = Account.current
    @workspace = workspace
    @template = Workspace::TEMPLATE_TYPE_BY_ID[workspace.template_type]
    @selected_request_type = selected_request_type
    @ticket_type_field = @account.ticket_fields.find_by(field_type: 'default_ticket_type')
  end

  def perform
    choices = []
    if @workspace.it_like_template?
      choices.push(display_id_by_name[TicketConstants::INCIDENT])
      choices.push(display_id_by_name[TicketConstants::SERVICE_REQUEST]) if display_id_by_name.key?(TicketConstants::SERVICE_REQUEST)
      choices.push(display_id_by_name[TicketConstants::ALERT]) if display_id_by_name.key?(TicketConstants::ALERT)
    else
      request_type = @selected_request_type || Workspace::TEMPLATE_DEFAULT_REQUEST_TYPES[@template]
      choices.push(display_id_by_name[request_type])
    end
    Rails.logger.tagged("ESM-TYPE-CHOICE-FIXTURE") { Rails.logger.info("ticket type choices:: #{choices.inspect}") }
    begin
      mapping = Helpdesk::FieldChoiceWsMapping.create(account_id: @account.id, field_id: @ticket_type_field.id,
                                                      workspace_id: @workspace.display_id, choice_options: { enabled_choices: choices }.to_json)
      unless mapping.persisted?
        if mapping.errors.any?
          Rails.logger.tagged("ESM-TYPE-CHOICE-FIXTURE") do
            Rails.logger.error(" Mapping creation failed: #{mapping.errors.full_messages.join(', ')} | Context: { workspace_id: #{@workspace.display_id}, field_id: #{@ticket_type_field.id}, choices: #{choices.inspect}, account_id: #{@account.id} }")
          end
        else
          Rails.logger.tagged("ESM-TYPE-CHOICE-FIXTURE") do
            Rails.logger.error(" Mapping not persisted but no validation errors found. Attributes: #{mapping.attributes.inspect} | Context: { workspace_id: #{@workspace.display_id}, field_id: #{@ticket_type_field.id}, choices: #{choices.inspect}, account_id: #{@account.id} }")
          end
        end
      end
    rescue => e
      Rails.logger.tagged("ESM-TYPE-CHOICE-FIXTURE") do
        Rails.logger.error(" Exception during mapping creation: #{e.class}: #{e.message} | Backtrace: #{e.backtrace.join("\n")} | Context: { account_id: #{@account.id} }")
      end
    end
  end

  def display_id_by_name
    @_display_id_by_name ||= begin
      @ticket_type_field.picklist_values.each_with_object({}) do |pv, hsh|
        hsh[pv.value] = pv.display_id
      end
    end
  end
end

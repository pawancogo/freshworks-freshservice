# frozen_string_literal: true
class Helpdesk::FieldChoiceWsMapping < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern
  self.primary_key = :id
  self.table_name = :helpdesk_picklist_ws_mapping

  belongs_to_account
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  belongs_to :helpdesk_ticket_field, class_name: 'Helpdesk::TicketField', inverse_of: :field_choice_ws_mappings, foreign_key: :field_id
  validate :validate_ticket_type
  handle_sandbox_operation parent_module: 'helpdesk/ticket_field', parent_column: :field_id

  after_commit :clear_ticket_fields_cache, on: :create

  def enabled_choices
    value = self[:choice_options]
    if value.present?
      parsed_value = value.is_a?(String) ? JSON.parse(value)['enabled_choices'] : value['enabled_choices']
    end
    parsed_value
  end

  def enabled_choices=(val)
    self[:choice_options] = {enabled_choices: val}.to_json
  end

  def enabled_picklist_api_names
    helpdesk_ticket_field.level1_choices.collect { |choice| choice.api_name if enabled_choices.include?(choice.display_id) }.compact
  end

  private

  def validate_ticket_type
    return unless helpdesk_ticket_field&.ticket_type_field?
    enabled_choices.each do |choice_id|
      errors.add(:enabled_choices, I18n.t('activerecord.errors.messages.inclusion')) unless selected_type_in_ws?(choice_id)
    end
  end

  def selected_type_in_ws?(choice_id)
    workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id]
    workspace ||= Account.current.workspaces.find_by(display_id: workspace_id)
    Rails.logger.info "Workspace found: #{workspace.inspect}"
    ticket_types = workspace.it_like_template? ? TicketConstants::IT_WORKSPACE_TYPES.keys : TicketConstants.business_sr_type_names.keys
    picklist_choices = helpdesk_ticket_field.level1_choices.collect { |c| c.display_id if ticket_types.include?(c.value) }&.compact
    picklist_choices.include?(choice_id)
  end

  def clear_ticket_fields_cache
    workspace.clear_ticket_fields_from_cache
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: Helpdesk::TicketField.name, workspace_id: workspace.display_id)
  end
end

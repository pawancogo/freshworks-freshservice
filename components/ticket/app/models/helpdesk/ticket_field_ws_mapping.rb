# frozen_string_literal: true
class Helpdesk::TicketFieldWsMapping < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern
  self.primary_key = :id
  self.table_name = :helpdesk_ticket_field_ws_mapping

  belongs_to_account
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  belongs_to :ticket_field, class_name: 'Helpdesk::TicketField', foreign_key: :field_id, inverse_of: :ws_field_mappings

  handle_sandbox_operation parent_module: 'helpdesk/ticket_field', parent_column: :field_id

  validate :check_workspace_id_name, unless: -> { Account.current&.new_signup? }

  def self.mapping_condition
    if Workspace.current.present?
      Workspace.current.display_id
    else
      Workspace.primary_workspace.display_id
    end
  end

  private

  def check_workspace_id_name
    errors.add(:base, I18n.t('js_translations.business_rules.validation_error.invalid_workspace_mapping')) if ticket_field&.workspace_field?
  end
end

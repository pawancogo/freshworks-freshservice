# frozen_string_literal: false

class UserLoadConfig < ApplicationRecord
  include Itil::Public::Concerns::AssociationUpdater

  self.table_name = 'user_module_load_configs'
  self.primary_key = :id

  belongs_to_account

  attr_accessor :skip_association_update, :model_changes

  delegate :helpdesk_agent?, to: :user

  belongs_to :user, class_name: 'User', inverse_of: :workload_configs

  handle_associations_updated_at parent_entity: :user, update_when: proc { push_agent_changes_to_central? }

  # Enum for module types
  enum module_name: {
    'ticket' => 1
  }

  # This constant referred in service_objects/user/user_create.rb
  MODULE_TYPES_SUPPORTED = %w(ticket)

  DEFAULT_LOAD_LIMIT = 5

  validates :module_name, presence: true

  before_save :collect_model_changes

  private

  def collect_model_changes
    @model_changes = changes.symbolize_keys
  end

  def push_parent_entity_changes_to_central
    agent_obj = user.agent
    @model_changes.key?(:load_limit) ? agent_obj.push_association_to_central : agent_obj.push_agent_to_route_iq
  end

  def push_agent_changes_to_central?
    Account.current.route_iq_enabled? && (helpdesk_agent? && ((skip_association_update == false) || (transaction_include_any_action?([:update]))))
  end
end

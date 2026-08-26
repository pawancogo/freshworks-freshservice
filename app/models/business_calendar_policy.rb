# frozen_string_literal: true
class BusinessCalendarPolicy < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern
  include Workspace::ModelMethods
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern

  MODULE_TYPES = {
    ticket: 1,
    change: 2,
    problem: 3
  }

  MAX_POLICIES = 150
  MAX_CONDITIONS = 50

  enum module_type: MODULE_TYPES

  belongs_to_account
  belongs_to :workspace, primary_key: :display_id
  belongs_to :business_calendar

  after_commit :update_dependency_im_configuration

  handle_record_not_unique(index: 'index_on_account_id_name_module_type_workspace_id', message: { name: I18n.t('admin.workflow.name_taken') })
  handle_sandbox_operation parent_module: 'business_calendar', parent_column: :business_calendar_id
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

  scope :by_module_type, -> (module_type) { where(module_type: module_type) if module_type }
  default_scope { order('position ASC') }

  alias_attribute :configuration_label, :name

  def condition_data
    data['conditions'] || {}
  end

  def update_dependency_im_configuration
    business_calendar.populate_configuration
  end

  private

  def config_module_type
    "#{module_type.capitalize}BusinessCalendarPolicyConfiguration".to_sym
  end

  def api_name_scoper
    Account.current.business_calendar_policies.where(module_type: module_type, workspace_id: workspace_id)
  end 
end

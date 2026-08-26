StateMachine.account_class = "Account"
StateMachine.user_class = "User"

module Helpdesk::Initializers::StateMachineExtensions

  def self.included(base)
    base.class_eval do
      include ::InstanceManagementConcerns::SandboxConcern
      include ::UtilityConcerns::CentralService
      include Itil::SaveModelChanges
      include Itil::StateFlowCentralMethods
      include ::InstanceManagementConcerns::ApiNameGenerator
      include ::InstanceManagement::ConfigurationConcern
      scope :visible, -> { where.not(status: StateMachine::StateFlow::STATES[:archive]) }
      alias_attribute :title, :name
      populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

      central_publishable central_target: :change_lifecycle, blueprint: StateMachine::StateFlowBlueprint
      handle_sandbox_operation
      after_commit :update_parent_dependency
    end

    base.alias_method :archive!, :archive_with_itil!
    base.alias_method :archive_without_itil!, :archive!
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  def parent
    Account.current.stateflows.find_by(id: parent_id)
  end

  def config_module_type
    :StateFlowConfiguration
  end

  def delete_configuration?
    status == StateMachine::StateFlow::STATES[:archive]
  end

  def draft?
    StateMachine::StateFlow::STATES[:draft].eql?(status)
  end

  def populate_configuration?
    status == StateMachine::StateFlow::STATES[:active] || status == StateMachine::StateFlow::STATES[:inactive] || (status == StateMachine::StateFlow::STATES[:draft] && parent_id.blank?)
  end

  def archive_with_itil!
    update!(status: StateMachine::StateFlow::STATES[:archive], name: "#{name} #{Time.now.utc.to_i}", api_name: "#{api_name}_#{Time.now.utc.to_i}")
  end

  def child_stateflow
    return nil if id.blank?
    Account.current.stateflows.find_by(parent_id: id, status: StateMachine::StateFlow::STATES[:draft])
  end

  def update_parent_dependency
    return unless status == StateMachine::StateFlow::STATES[:draft]
    parent&.populate_configuration
  end
end

module StateTransitionExtension
  extend ActiveSupport::Concern

  included do
    include ::InstanceManagementConcerns::SandboxConcern
    handle_sandbox_operation parent_module: 'state_machine/state_flow', parent_column: :state_flow_id
  end
end
Rails.application.reloader.to_prepare do
StateMachine::StateTransition.include(StateTransitionExtension)

StateMachine::StateFlow.send :include, Helpdesk::Initializers::StateMachineExtensions
end

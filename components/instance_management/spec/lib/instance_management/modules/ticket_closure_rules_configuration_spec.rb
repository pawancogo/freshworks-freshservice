# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::TicketClosureRulesConfiguration, instance_management: true do
  include TicketHelper

  before do
    @account = @source_account
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:can_populate_configuration?).and_return(true)
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'TicketClosureRulesConfiguration', _partial_status: false, _partial_status: false, global: true, delete_case: false, same_name_case: false, increment_case: false, versioning_enabled_module: true}

  private

  def successful_import_model
    create_config
  end

  def expected_keys
    %i[config config_type]
  end

  def update_attribute_value
    [:config, status_based_config]
  end

  def new_model_data_from_source
    create_config
  end

  def create_config
    ticket_closure_rules_config = {ticket: {
        incident: status_based_config,
        service_request: status_based_config,
        alert: status_based_config
      },
      workspace: Workspace.current
    }
    Config.ws_closure_rules_ticket = ticket_closure_rules_config.deep_dup
    Config.where(account_id: Account.current.id, workspace_id: Workspace.current.display_id, config_type: Config::TYPES[:closure_rules_ticket]).last
  end

  def status_based_config
    base_config = ["check_ticket_incompleted_tasks", "check_child_tickets_closed_or_resolved"]
    status_based_config = {closed: base_config,resolved: base_config}
  end

  def model_for_api_name(config = nil)
    @target_account.make_current
    Config.where(account_id: @target_account.id, config_type: Config::TYPES[:closure_rules_ticket]).destroy_all
    @source_account.make_current
    create_config
  end

  def model_scoper
    Config.where(account_id: Account.current.id, workspace_id: Workspace.current.display_id, config_type: Config::TYPES[:closure_rules_ticket])
  end

  def api_name_attribute
    :config
  end

  def api_name_value(model)
    model.config_type.to_s
  end

  def update_api_name_attribute(model)
    model.update(config: status_based_config)
  end

  def fetch_model_with_api_name(model)
    model_scoper.find_by(config_type: model.config_type)
  end
end

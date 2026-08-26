# frozen_string_literal: true
module ConfigHelper
  def create_ticket_config(params = {})
    closure_rules = FactoryBot.build(:config,
                                    account_id: @account.id,
                                    config: params[:config] || {ticket: {incident: {closed: [], resolved: []}, service_request: {closed: [], resolved: []}}},
                                    config_type: ::Config::TYPES[:closure_rules_ticket],
                                    created_at: Time.zone.now.to_f,
                                    updated_at: Time.zone.now.to_f,
                                    workspace_id: params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id)
    closure_rules.save
    closure_rules
  end

  def create_problem_config(params = {})
    closure_rules = FactoryBot.build(:config,
                                      account_id: @account.id,
                                      config: params[:config] || {problem: {closed: []}},
                                      config_type: ::Config::TYPES[:closure_rules_problem],
                                      created_at: Time.zone.now.to_f,
                                      updated_at: Time.zone.now.to_f,
                                      workspace_id: params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id)
    closure_rules.save
    closure_rules
  end

  def create_asset_association_config(module_name, fields)
    config = fields.each_with_index.map do |field, index|
      name_or_type_field_id = field.is_a?(String) ? :name : :type_field_id
      {"#{name_or_type_field_id}": field, position: index + 1}
    end
    FactoryBot.create(:config,
      account_id: @account.id,
      config: {asset_association_fields: config},
      config_type: ::Config::TYPES["#{module_name.to_s}_asset_fields".to_sym],
      created_at: Time.zone.now.to_f,
      updated_at: Time.zone.now.to_f)
  end

  def create_asset_filter_config(config, module_type)
    FactoryBot.create(:config,
      account_id: @account.id,
      config: {filter: config},
      config_type: ::Config::TYPES["#{module_type}_asset_fields".to_sym],
      created_at: Time.zone.now.to_f,
      updated_at: Time.zone.now.to_f)
  end

  # this method will return a new config if there are no excptions else will print the message and retuen nil
  def create_or_update_config(config_type, config, workspace_id = nil)
    filter_config = Config.find_or_create_by(account_id: @account.id, config_type: ::Config::TYPES[config_type.to_sym], workspace_id: workspace_id)
    filter_config.config = config
    filter_config.save!
    filter_config
  end
end

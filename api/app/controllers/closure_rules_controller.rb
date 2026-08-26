# frozen_string_literal: true
class ClosureRulesController < ApiApplicationController

  include Admin::ClosureRulesHelper
  include DefaultLocaleConcern
  skip_before_action :build_object
  before_action(only: :update_problem_rules) { |c| c.requires_feature :itil_modules }

  def index
    @response_data = { closure_rules: Config.send("ws_closure_rules_#{params[:type]}_config", Workspace.current.display_id) }
    render "/response", status: :ok
  end

  def update_ticket_rules
    begin
      @construction_hash = { ticket: @closure_rules_ticket_template[:ticket].deep_dup }
      construct_config_hash(@construction_hash, [])
      @closure_rules_ticket[:ticket] = @construction_hash[:ticket]
      create_alert_type_closure_rules
      @closure_rules_ticket[:workspace] = Workspace.current
      Config.ws_closure_rules_ticket = @closure_rules_ticket
      msg = I18n.t('closure_rules.msg.ticket_success_msg')
      flag = true
    rescue => e
      flag = false
      msg = I18n.t('closure_rules.msg.ticket_failure_msg')
    end
    @response_data = {success: flag, msg: msg}
    render "/response"
  end

  def update_problem_rules
    begin
      @construction_hash = { problem: @closure_rules_problem_template[:problem].deep_dup }
      construct_config_hash(@construction_hash, [])
      @closure_rules_problem[:problem] = @construction_hash[:problem]
      @closure_rules_problem[:workspace] = Workspace.current
      Config.ws_closure_rules_problem = @closure_rules_problem
      msg = I18n.t('closure_rules.msg.problem_success_msg')
      flag = true
    rescue
      flag = false
      msg = I18n.t('closure_rules.msg.problem_failure_msg')
    end
    @response_data = {success: flag, msg: msg}
    render "/response"
  end

  private

    def validate_filter_params
      params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, [:type])
      params[:type] ||= 'ticket'
      render_errors({ type: 'invalid type' }) and return unless params[:type].in?(%w(ticket problem))
    end

    def requires_feature_for_index
      requires_feature(:itil_modules)
    end

    def validate_action_feature?
      index? and params[:type].eql?('problem')
    end

    def create_alert_type_closure_rules
      @closure_rules_ticket[:ticket][:alert] = @closure_rules_ticket[:ticket][:incident].deep_dup # as of now using the incident closure rules for alert type
    end

    def construct_config_hash(module_level_hash,hierarchy_array)
        if module_level_hash.is_a?(Hash)
          module_level_hash.each do |k,v|
            construct_config_hash(v,hierarchy_array + [k])
          end
        else
          validate_method_names(hierarchy_array,module_level_hash.flatten)
        end
    end

    def validate_method_names(method_array,validation_rules)
        verified_rules = []
        selected_rules = params.dig(*method_array)
        selected_rules.each do |rule|
          if validation_rules.include?(rule)
            verified_rules.push(rule)
          end
        end
        @construction_hash.dig(*method_array).clear.push(*verified_rules)
    end

    def admin_module
      true
    end
end
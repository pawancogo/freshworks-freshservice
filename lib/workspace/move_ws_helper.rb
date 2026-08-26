# frozen_string_literal: true
module Workspace::MoveWsHelper
  private

  def validate_move_ws
    defined?(super) ? super : params[cname] = params.require(cname).permit(*([:workspace_id]))
  end

  def verfiy_ws_move_parameters
    api_validation = Itil::MoveWorkspaceValidation.new(validate_move_ws)
    return if api_validation.valid?
    render_custom_errors(api_validation, true)
  end
  alias_method :validate_move_ws_params, :verfiy_ws_move_parameters

  def sanitize_ws_move_parameters(privilege_name, agent_key = nil, group_present = false, **options)
    # adding this even group ID is not sent in request
    module_name = options[:module_name] || nil
    params[cname].merge!(group_id: nil) if group_present && !params[cname].key?(:group_id)
    params[cname].merge!("#{agent_key}": nil) if agent_key.present? && !params[cname].key?(agent_key)
    delegator_param = params[cname].merge({privilege_name: privilege_name, agent_key: agent_key&.to_s, module_name: module_name})
    api_delegator = Itil::MoveWorkspaceDelegator.new(delegator_param)
    return if api_delegator.valid?
    render_custom_errors(api_delegator, true)
  end
end

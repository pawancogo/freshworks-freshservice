# frozen_string_literal: true

class ConfigTransformer < InstanceManagementTransformer
  def transform(export, _config, _options = {})
    export[:config] || return
    case export[:config_type]
    when Config::TYPES[:requested_for]
      ::InstanceManagement::Utils.each_requested_for_condition(export[:config]) do |cond, mod, _klass|
        o = mod.find_by(id: cond['value'])
        o && (cond['value'] = o.entity_api_name)
        o || (cond['value'] = ::InstanceManagement::Utils.apply_not_transformed_mark(cond['value']))
      end
    end
  end
end

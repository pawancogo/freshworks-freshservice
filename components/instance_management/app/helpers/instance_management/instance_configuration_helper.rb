# frozen_string_literal: true
module InstanceManagement
  module InstanceConfigurationHelper
    MSP_MODULE_TYPES = %w(RequesterGroupConfiguration DepartmentFieldConfiguration UserConfiguration DepartmentConfiguration)
    PICK_IM_DEP_ROOT_MODS = %w(Itil::PicklistValue Itil::SharedPicklistValue Helpdesk::PicklistValue)

    def transform_module_type(module_type)
      lang = User.current.language
      module_type = "#{module_type}_old" if module_type == 'UserFieldConfiguration' && Account.current.old_sandbox? # To-Do: Remove user_field_configuration_old key from all languages during old_sandbox cleanup
      return I18n.t("instance_management.configurations_label.#{module_type.underscore}", locale: lang) unless Account.current.msp_enabled?
      module_type_key = module_type.in?(MSP_MODULE_TYPES) ? "#{module_type.underscore}_msp" : module_type.underscore
      I18n.t("instance_management.configurations_label.#{module_type_key}", locale: lang)
    end

    def instance_config_admin_home_order(target_workspace = nil)
      ic_order = InstanceManagement::InstanceModulesConfiguration.instance_admin_home_order
      ic_order += Itil::EmailNotification.email_notifications_order(target_workspace)
      ic_order
    end

    def flags_enabled?(flags)
      flags.all? { |flag| Account.current.safe_send("#{flag}?") }
    end

    def flags_ignored?(flags)
      !flags.any? { |flag| Account.current.safe_send("#{flag}?") }
    end

    def features_enabled?(features)
      Account.current.has_features?(features)
    end

    def transform_feature_config(configs)
      configs = transform_hr_feature_config(configs) if Account.current.old_sandbox?
      configs
    end

    def transform_hr_feature_config(configs)
      return configs unless configs.key?('UserFieldConfiguration')
      configs['UserFieldConfiguration'] = {
        global: true,
        reorderable: true
      }
      configs
    end

    def filtered_global_module_order
      module_order(InstanceManagement::InstanceModulesConfiguration.global_configurations)
    end

    def filtered_local_module_order
      module_order(InstanceManagement::InstanceModulesConfiguration.local_configurations)
    end

    def module_order(configurations)
      configurations.reject { |_, config_meta| should_skip_module?(config_meta) }
    end

    def should_skip_module?(config_meta)
      flags_ignored = config_meta[:flags_ignored] ? flags_ignored?(config_meta[:flags_ignored]) : true
      return true unless flags_ignored
      (config_meta[:flags_required].present? && !flags_enabled?(config_meta[:flags_required])) || (config_meta[:features_required].present? && !features_enabled?(config_meta[:features_required].map(&:to_sym)))
    end
  end
end

# frozen_string_literal: true
module Workspace::ModelMethods

  ASSOCIATION_MOD_MAPPING = {"BusinessCalendar" => "business_calendar", "Helpdesk::SlaPolicy" => "sla_policies", "VaRule" => "all_supervisor_rules", "Helpdesk::OlaPolicy" => "ola_policies", "Itil::BusinessObject" => "business_objects"}
  
  def self.included(base)
    base.extend ClassMethods
  end

  module ClassMethods
    def unscope_workspace(current_ws, **opts)
      opts.merge!({account_id: Account.current.id, workspace_id: current_ws.workspace_condition})
      unscope(:where).where(opts)
    end

    def unscope_workspace_using_api_name(current_ws, **opts)
      opts.merge!({account_id: Account.current.id, workspace_api_name: current_ws.workspace_api_name_condition})
      unscope(:where).where(opts)
    end
  end

  def show_icon_in_rules?
    (Workspace.current.global_workspace? && workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) || (!Workspace.current.global_workspace? && workspace_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  end

  def uniq_item_name?(module_name)
    Sharding.run_on_replica { Workspace.bound_identifier.safe_send(module_name).where.not(id: id).exists?(name: name.strip) }
  end

  def validate_name_uniqueness
    module_name = ASSOCIATION_MOD_MAPPING[self.class.name]
    name_present = uniq_item_name?(module_name)
    return unless name_present
    errors.add(:name, message: I18n.t('sla_policy.name_taken'))
  end
end

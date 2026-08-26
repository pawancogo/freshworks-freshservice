# frozen_string_literal: true
class Sandbox::Callback::ConfigHandler
  
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    # will be implemented when needed
  end

  def perform_post_sync_callbacks
  	Config.clear_cache_for(:closure_rules_ticket)
    Config.clear_cache_for(:closure_rules_problem)
    Config.clear_cache_for(:requested_for)
    Config.clear_cache_for(:sla_policy)
  end
  
end

# frozen_string_literal: true

class UserPilotAnalyticsController < ApiApplicationController
  before_action :check_analytics_enabled
  skip_before_action :build_object, :load_object

  def attributes
    render_data({ company_attributes: compute_full_company_attributes })
  end

  private

  def check_analytics_enabled
    render_request_error(:require_feature, 403, feature: 'user_needs_to_opt_in') and return unless current_account.is_analytics_enabled?
  end

  # rubocop:disable Cop/CopDisableFinder, Metrics/AbcSize, Metrics/MethodLength
  def compute_full_company_attributes
    subscription = current_account.subscription_from_cache
    attributes = {
      # account related data
      account_id: current_account.id.to_s,
      account_domain: current_account.full_domain,
      account_created_at: current_account.created_at,
      account_mode: current_account.marketplace_sku,
      account_updated_at: current_account.updated_at,
      account_state: subscription.state,
      account_plan: current_account.plan_name,
      # misc
      try_higher_plan_enabled: current_account.try_higher_plan_enabled?,
      # freddy copilot addon
      freddy_copilot_addon_present: current_account.freddy_copilot_addon?
    }
    attributes.merge!(freddy_configs_attributes) if current_account.freddy_copilot_addon?
    attributes[:trial_days_left] = subscription.trial_days if subscription.trial?
    begin
      attributes.merge!({
        # entity counts
        agent_size: current_account.agents_from_cache.count,
        business_hours_configured: current_account.business_calendar_policies.exists?,
        sla_policy_configured: current_account.sla_policies.non_default.active.exists?,
        solution_articles_configured: current_account.solution_articles.exists?,
        portals_configured: current_account.portals.exclude_main_portal.exists?,
        tickets_count: current_account.tickets.count,
        tickets_resolved_count: current_account.tickets.resolved.use_index(:index_status_account_id_and_workspace_id_created_desc).count,
        changes_count: current_account.itil_changes.count,
        changes_resolved_count: current_account.itil_changes.resolved.use_index(:index_itil_changes_on_account_id_and_status_and_created_at).count,
        releases_count: current_account.releases.count,
        problems_count: current_account.problems.count,
        workspaces_count: current_account.workspaces_from_cache.count,
        extra_workspaces_created: current_account.workspaces_from_cache.visible_ws_except_global_and_primary.exists?,
        custom_roles_configured: current_account.roles_from_cache.reject(&:default?).present?,
        major_incidents_created: current_account.tickets.major_incidents.exists?,
        workflows_configured: current_account.workflows.exists?,
        service_catalog_items_count: current_account.catalog_items.active.count
      })
      # try higher plan related data
      trial_subscription = current_account.trial_subscriptions.last if current_account.trial_subscriptions.last.present? && current_account.trial_subscriptions.last.active?
      if trial_subscription.present?
        existing_plans = SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID
        attributes[:try_higher_plan_trial_days_left] = (trial_subscription.ends_at - Time.now.utc).to_i / 86400
        attributes[:try_higher_plan_trial_plan] = existing_plans[trial_subscription.trial_plan]
        attributes[:try_higher_plan_trial_existing_plan] = existing_plans[trial_subscription.from_plan]
      end
    rescue => e
      Rails.logger.error("Error computing full company attributes: #{e.message}")
    end
    attributes
  end

  def freddy_configs_attributes
    {
      # freddy AI Agent configs
      freddy_ai_agent_virtual_agent_summary_enabled: FreddyConfigs.va_summary_enabled?,
      freddy_ai_agent_for_support_portal_enabled: FreddyConfigs.virtual_agent_portal_enabled?,
      freddy_ai_agent_email_bot_enabled: FreddyConfigs.email_bot_enabled?,
      # freddy AI Copilot Configs
      freddy_ai_copilot_solution_article_generator_enabled: FreddyConfigs.sa_generator_enabled?,
      freddy_ai_copilot_knowledge_content_recommendations_enabled: FreddyConfigs.kbase_insights?,
      freddy_ai_copilot_reply_suggester_enabled: FreddyConfigs.response_suggester_enabled?,
      freddy_ai_copilot_ticket_summary_enabled: FreddyConfigs.ticket_summary_enabled?,
      freddy_ai_copilot_writing_assistant_enabled: FreddyConfigs.writing_assistant_enabled?,
      freddy_ai_copilot_ticket_resolution_notes_enabled: FreddyConfigs.ticket_resolution_notes_enabled?,
      freddy_ai_copilot_survey_assist_enabled: FreddyConfigs.survey_assist_enabled?,
      freddy_ai_copilot_translations_enabled: FreddyConfigs.translations?,
      freddy_ai_copilot_similar_incident_suggester_enabled: FreddyConfigs.similar_incident_suggester_enabled?,
      freddy_ai_copilot_agent_skills_routing_enabled: FreddyConfigs.agent_skill_routing_enabled?,
      freddy_ai_copilot_ticket_field_suggester_enabled: FreddyConfigs.ticket_field_suggester_enabled?,
      freddy_ai_copilot_test_case_generator_enabled: FreddyConfigs.test_case_generator_enabled?,
      freddy_ai_copilot_canned_response_suggestion_enabled: FreddyConfigs.canned_response_config?,
      freddy_ai_copilot_solution_article_suggestion_enabled: FreddyConfigs.solution_article_config?,
      freddy_ai_copilot_post_incident_report_enabled: FreddyConfigs.freddy_post_incident_report_enabled?,
      freddy_ai_copilot_initiating_change_suggester_enabled: FreddyConfigs.initiating_change_suggester_enabled?,
      # freddy proactive insights
      freddy_ai_insights_proactive_insights_enabled: FreddyConfigs.freddy_insights?
    }
  end
  # rubocop:enable Cop/CopDisableFinder, Metrics/AbcSize, Metrics/MethodLength
end

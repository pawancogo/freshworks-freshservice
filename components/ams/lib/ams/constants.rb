# frozen_string_literal: true

module Ams
  module Constants
    extend self

    APP_KEY = 'APP-KEY'
    TOKEN = 'TOKEN'
    ACCOUND_ID = 'Account-Id'

    INDEX_FIELDS = %w( service filter sort_by dir view).freeze

    ACCOUNT_FIELDS = %i( ref_account_id name domain_name system_user_id external_domain state)

    ALERT_SEVERITY = {
      ok: 51,
      warning: 101,
      error: 151,
      critical: 201
    }.freeze

    ALERT_STATE = {
      open: 1,
      resolved: 2,
      reopen: 3
    }.freeze

    TICKET_TYPE = {
      major_incident: 8
    }

    PAYLOAD_KEY = {
      account_id: :ref_account_id,
      name: :name,
      domain: :domain_name,
      system_user_id: :system_user_id,
      full_domain: :external_domain,
      workspace_id: :workspace_id,
      workspace_state: :state,
      flags: :flags,
      freshid_org_uid: :freshid_org_uid,
      sandbox: :sandbox,
      sandbox_account: :sandbox_account,
      parent_account_id: :parent_ref_account_id
    }.freeze

    ENDPOINTS = {
      alert: '/api/_/ams/alerts',
      alert_rule: '/api/_/ams/alert_rules',
      alert_logs: '/api/_/ams/alerts/%{id}/logs',
      alert_activities: '/api/_/ams/alerts/%{id}/activities',
      alert_note: '/api/_/ams/alerts/%{alert_id}/notes',
      unarchive_alert: '/api/_/ams/alerts/%{id}/unarchive',
      tags: '/api/_/ams/search/suggest/tags',
      resource: '/api/_/ams/search/suggest/resource',
      bulk_update: '/api/_/ams/alerts/bulk_update',
      source: '/api/_/ams/sources',
      integration: '/api/_/ams/integrations',
      integration_asset_mapping: '/api/_/ams/integrations/%{id}/asset-mappings',
      integration_autocomplete: '/api/_/ams/integrations/autocomplete',
      regex_validate: '/api/_/ams/integrations/validate-regex',
      filter: '/api/_/ams/search/filter/alerts',
      bulk_destroy: '/api/_/ams/alerts?ids=%{ids}',
      alert_intelligence: '/api/_/ams/alert-intelligence',
      automation_setting: '/api/_/ams/automation-settings',
      alert_global_search: '/api/_/ams/search/global/alerts'
    }.freeze

    CHANNEL_URI = '/api/_/ams/channel'

    CHANNEL_ENDPOINTS = {
      accounts: "#{CHANNEL_URI}/accounts",
      alerts: "#{CHANNEL_URI}/alerts",
      integrations: "#{CHANNEL_URI}/integrations",
      delink_integrations: "#{CHANNEL_URI}/integrations/delink?asset_id=%{asset_id}",
      link_asset_candidate: "#{CHANNEL_URI}/asset-mappings/%{id}/link-asset",
      bulk_delete_asset_mappings: "#{CHANNEL_URI}/asset-mappings/bulk-delete?ids=%{ids}",
      primary_alert: "#{CHANNEL_URI}/tickets/%{id}/primary_alert", # {id} refers to display_id
      link_assets: "#{CHANNEL_URI}/alerts/%{alert_id}/alert-assets",
      linked_alerts_for_asset: "#{CHANNEL_URI}/assets/%{asset_id}/alerts",
      forget_user: "#{CHANNEL_URI}/accounts/%{a_id}/forget_user?user_id=%{user_id}",
      erm_sync: "#{CHANNEL_URI}/accounts/%{a_id}/erm_sync",
      workspace: "#{CHANNEL_URI}/workspaces",
      ams_account: "#{CHANNEL_URI}/accounts",
      bulk_update: "#{CHANNEL_URI}/alerts/bulk_update"
    }.freeze

    AUTOMATED_MAPPING_ERRORS = {
      multiple_assets: 'MULTIPLE_ASSET_MATCH',
      no_item: 'NO_ASSET_FOUND'
    }

    # For the below routes and actions, we don't set current_workspace
    ACCOUNT_CONTEXT_ROUTES = {
      alert: %i( index show tags resource logs activities update destroy bulk_update bulk_destroy attach detach ticket ),
      alert_note: %i( index create update destroy ),
      integration: %i( autocomplete ),
      source: %i( index show ),
      integration_asset_mapping: %i( index ),
      service_integration: %i( index ),
      ticket: %i( index search),
      alert_view: %i(update_preference)
    }.freeze

    # This constant should be in-sync with the ACCOUNT_CONTEXT_ROUTES constants
    # in the 'lib/constants/app_constants.rb' file, present in ams repository.
    ACCOUNT_CONTEXT_ROUTES_PATH = [
      '/api/_/ams/search/filter/alerts',
      '/api/_/ams/alerts',
      '/api/_/ams/alerts/tags',
      '/api/_/ams/alerts/resource',
      '/api/_/ams/alerts/bulk_update',
      '/api/_/ams/alerts/bulk_destroy',
      '/api/_/ams/alert_note',
      '/api/_/ams/integrations/autocomplete',
      '/api/_/ams/sources'
    ].freeze

    MAX_ASSET_IDS = 25

    def ticket_params
      @ticket_safe_params ||= %w(
        subject priority requester_id status description
        tags alert_ids group_id department_id impact
        urgency ticket_type category sub_category item_category workspace_id
      ).freeze
    end

    def alert_states
      ALERT_STATE.map { |state, id| [id, I18n.t("ticket.alert_fields.states.#{state}")] }
    end

    def alert_severities
      ALERT_SEVERITY.map { |severity, id| [id, I18n.t("ticket.alert_fields.severities.#{severity}")] }
    end
  end
end

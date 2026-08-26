# frozen_string_literal: true

require_relative 'client'
require_relative 'constants'

module Citadel
  module AccountHelper
    attr_reader :client

    def initialize
      @client ||= Citadel::Client.new
    end

    def create_account(args = {})
      account = Account.current
      subscription = account.subscription_from_cache

      mapping_params = build_mapping_params(account, subscription)
      client.create_mapping(mapping_params)
      Rails.logger.info("Citadel account created for account #{account.id}")
    end

    def update_account(args)
      account = Account.current
      account_id = account.id
      existing_mapping = find_existing_mapping(account_id)

      if existing_mapping
        mapping_params = {}
        # Determine what fields to update based on args
        mapping_params[:tenantDomain] = args[:domain] if args[:domain]

        mapping_params[:accountPlan] = args[:plan] if args[:plan]

        mapping_params[:metadata] = update_metadata(existing_mapping, args[:metadata]) if args[:metadata]
        mapping_params[:extraDomains] = build_extra_domains(account, args[:extra_domains_action], existing_mapping) if args[:extra_domains_action]

        if mapping_params.present?
          client.update_mapping(existing_mapping["id"], mapping_params)
          Rails.logger.info("Citadel account updated for account #{account_id}")
        end
      else
        Rails.logger.info("No existing citadel mapping found for account #{account_id}, creating new one")
        create_account
      end
    end

    def delete_account(args)
      account_id = args[:account_id]
      existing_mapping = find_existing_mapping(account_id)
      if existing_mapping
        client.delete_mapping(existing_mapping["id"])
        Rails.logger.info("Citadel account deleted for account #{account_id}")
      else
        Rails.logger.info("No citadel mapping found to delete for account #{account_id}")
      end
    end

    def find_existing_mapping(tenant_id)
      response = client.get_mapping_by_tenant_id(tenant_id)
      return nil unless response
      response.body&.dig("mappings")&.first
    end

    private

    def build_mapping_params(account, subscription)
      extra_domains_action = 'add_alert_management_domains' if account.features_included?(:alert_management)
      {
        tenantId: account.id.to_s,
        tenantDomain: account.full_domain,
        targetShell: Constants::TARGET_SHELL,
        accountPlan: Subscription::CITADEL_SUBSCRIPTION_TYPES[subscription.state],
        product: Constants::PRODUCT,
        metadata: build_metadata(account, subscription),
        tenantShard: ActiveRecord::Base.current_shard_selection&.shard,
        extraDomains: build_extra_domains(account, extra_domains_action)
      }
    end

    def update_metadata(existing_mapping, metadata)
      base = JSON.parse(existing_mapping['metadata'].presence || '{}')
      metadata.transform_keys(&:to_s).each { |key, value| base[key] = value&.to_s }
      base.to_json
    end

    def build_metadata(account, subscription)
      {
        'account_type' => account.cloud_type&.to_s,
        'mrr' => subscription.cmrr&.to_s,
        'subscribed_agents' => subscription.agent_limit.nil? ? "0" : subscription.agent_limit.to_s,
        'fw-otel-organisation-domain' => account.organisation_domain&.to_s,
        'fw-otel-product-name' => Constants::PRODUCT,
        'fw-otel-product-account-id' => account.id&.to_s,
        'fw-otel-freshid-account-id' => account.freshid_account_id&.to_s,
        'fw-otel-acc-plan' => subscription.subscription_plan_id&.to_s,
        'fw-otel-organisation-id' => account.organisation&.org_uid
      }.compact.to_json
    end

    def build_extra_domains(account, extra_domains_action = nil, existing_mapping = nil)
      current_extra_domains = existing_mapping&.dig('extraDomains') || []
      account.portals.filter_map(&:portal_url) + handle_alert_management_domains(account, extra_domains_action, current_extra_domains)
    end

    def handle_alert_management_domains(account, extra_domains_action, current_extra_domains)
      alert_domains = current_extra_domains.select { |d| d.include?(Constants::ALERT_MANAGEMENT_HOST_US) }
      case extra_domains_action
      when 'portal_url_update'
        alert_domains
      when 'add_alert_management_domains'
        alert_domains.presence || [get_alert_service_url(account)]
      when 'remove_alert_management_domains'
        []
      else
        alert_domains
      end
    end

    def get_alert_service_url(account)
      pod_key = ShardMapping.fetch_by_account_id(account.id)&.pod_info
      region = CommonConstants::POD_NAME_REGION_MAP[pod_key]
      alerts_host = (region == 'us') ? Constants::ALERT_MANAGEMENT_HOST_US : "#{region}.#{Constants::ALERT_MANAGEMENT_HOST_US}"
      return "#{account.domain}.#{alerts_host}"
    end
  end
end

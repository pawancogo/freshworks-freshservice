# frozen_string_literal: true

module UserPortalMappings
  class FreshidSyncService < ApplicationService
    ACTION_METHOD_MAP = {
      Portal::UserMappingsUpdateWorker::ACTIONS[:create] => :create,
      Portal::UserMappingsUpdateWorker::ACTIONS[:reconcile] => :update,
      Portal::UserMappingsUpdateWorker::ACTIONS[:remove] => :update
    }.freeze

    def self.freshid_user_entry(action:, user:, version:)
      key = (ACTION_METHOD_MAP[action] == :create) ? :user_id : :id
      { key => user.freshid_user_id.to_s, version: version.to_i }
    end

    attr_reader :portal, :action, :add_entries, :remove_entries

    def initialize(portal:, action:, add_entries:, remove_entries:)
      @portal = portal
      @action = action
      @add_entries = add_entries
      @remove_entries = remove_entries
    end

    def call
      if portal.blank?
        Rails.logger.warn("FreshidSyncService: skipping FreshID sync, portal not present (deleted). action=#{action}")
        return
      end

      send(ACTION_METHOD_MAP[action])
    end

    private

    def create
      params = log_params.merge(add_entries: add_entries)
      Rails.logger.info("FreshidSyncService#create request: #{params.inspect}")
      response = ::Freshid::V2::Models::UserPortalMapping.create_user_portal_mappings_batch(
        freshid_account_id,
        freshid_portal_id,
        add_entries
      )
      Rails.logger.info("FreshidSyncService#create response: #{response.inspect}")
      response
    end

    def update
      params = log_params.merge(add_entries: add_entries, remove_entries: remove_entries)
      Rails.logger.info("FreshidSyncService#update request: #{params.inspect}")
      response = ::Freshid::V2::Models::UserPortalMapping.update_user_portal_mappings_batch(
        freshid_account_id,
        freshid_portal_id,
        add_entries,
        remove_entries
      )
      Rails.logger.info("FreshidSyncService#update response: #{response.inspect}")
      response
    end

    def log_params
      {
        account_id: portal.account_id,
        portal_id: portal.id,
        freshid_account_id: freshid_account_id,
        freshid_portal_id: freshid_portal_id
      }
    end

    def freshid_account_id
      Account.current.freshid_account_id.to_s
    end

    def freshid_portal_id
      portal.preferences['freshid_portal']['portal_id'].to_s
    end
  end
end

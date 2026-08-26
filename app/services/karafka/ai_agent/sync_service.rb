# frozen_string_literal: true

module Karafka
  module AiAgent
    class SyncService < ApplicationService
      attr_reader :event, :payload, :model_properties, :model_changes, :associations, :action_epoch, :account_id

      def initialize(event:, payload:, model_properties: nil, model_changes: nil, associations: nil, action_epoch: nil, account_id:)
        @event = event
        @payload = payload
        @model_properties = model_properties
        @model_changes = model_changes
        @associations = associations
        @action_epoch = action_epoch
        @account_id = account_id
      end

      def call
        Karafka::AiAgent::SyncServiceFactory.build(
          event: event,
          payload: payload,
          model_properties: model_properties,
          model_changes: model_changes,
          associations: associations,
          action_epoch: action_epoch,
          account_id: account_id
        ).call
      rescue => e
        Rails.logger.error("AiAgent SyncService - Error processing event #{event}: #{e.message}")
        Rails.logger.error("AiAgent SyncService - Backtrace: #{e.backtrace}")
        raise e  # Re-raise to let consumer handle the failure properly
      end
    end
  end
end

# frozen_string_literal: true

module Karafka
  module Approval
    class SyncService < ApplicationService
      attr_reader :event, :model, :model_changes, :associations, :action_epoch

      def initialize(event:, model:, model_changes:, associations:, action_epoch:)
        @event = event
        @model = model
        @model_changes = model_changes
        @associations = associations
        @action_epoch = action_epoch
      end

      def call
        Karafka::Approval::SyncServiceFactory.build(event: event, model: model, model_changes: model_changes, associations: associations, action_epoch: action_epoch).call
      end
    end
  end
end

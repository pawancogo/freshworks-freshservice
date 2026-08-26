# frozen_string_literal: true

module Karafka
  module Itam
    class SyncService < ApplicationService
      attr_reader :event, :model
      attr_accessor :entity_name

      def initialize(event:, model:)
        @event = event
        @model = model
        @entity_name = model['object_type']
      end

      def call
        Karafka::Itam::SyncServiceFactory.build(event: event, model: model).call
      end
    end
  end
end

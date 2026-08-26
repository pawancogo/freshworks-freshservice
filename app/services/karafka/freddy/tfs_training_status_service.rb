# frozen_string_literal: true

module Karafka
  module Freddy
    class TfsTrainingStatusService < ApplicationService
      attr_reader :event, :payload

      def initialize(event:, payload:)
        @event = event
        @payload = payload
      end

      def call
        return unless Account.current.tfs_unification?
        return unless tfs_config_enabled?
        return if model_properties.blank?

        @status = status
        update_trained_data
      end

      private

      def tfs_config_enabled?
        tfs_config.present? && tfs_config[:enabled]
      end

      def model_properties
        @model_properties ||= payload['model_properties']
      end

      def status
        model_properties['status']
      end

      def tfs_config
        @tfs_config ||= Config.ml_tfs_config
      end

      def field
        @field ||= begin
          name = model_properties['name'].to_s
          ::Freddy::CopilotConstants::TFS_CONFIG_TO_TICKET_FIELD.key(name.to_sym) || name
        end
      end

      def update_trained_data
        return if @status.blank?
        return if tfs_config.blank?
        return unless tfs_config[:fields].include?(field)

        Config.transaction do
          config_record = Config.unscoped_config(:ml_tfs).lock.first
          next if config_record.blank?

          config_hash = config_record.config.with_indifferent_access
          send_email = config_hash[:trained_data].blank? && @status == ::Freddy::CopilotConstants::TFS_TRAINING_PAYLOAD_STATUS[:success]

          updated = TfsTrainedDataUpdater.new(
            tfs_config: config_hash,
            field: field,
            status: @status,
            config_record: config_record
          ).call
          trigger_email if updated && send_email
        end
      end

      def trigger_email
        SidekiqWorker.enqueue(Ml::TicketFieldSuggester::SendEligibilityEmail, fields: [])
      end
    end
  end
end

# frozen_string_literal: true

module Karafka
  module Freddy
    class TfsTrainedDataUpdater < ApplicationService
      PAYLOAD_STATUS = ::Freddy::CopilotConstants::TFS_TRAINING_PAYLOAD_STATUS
      TRAINING_ISSUE_BY_STATUS = {
        PAYLOAD_STATUS[:success] => nil,
        PAYLOAD_STATUS[:insufficient_data] => 'insufficient_data',
        PAYLOAD_STATUS[:partially_insufficient_data] => 'partially_insufficient_data'
      }.freeze

      def initialize(tfs_config:, field:, status:, config_record: nil)
        @tfs_config = tfs_config
        @field = field
        @status = status
        @config_record = config_record
      end

      def call
        return false if tfs_config.blank? || @status.blank?

        add_or_replace_trained_data_row(@field, build_trained_data_row(@field))
        persist_merged_config
        true
      end

      private

      attr_reader :tfs_config, :config_record

      def persist_merged_config
        merged = merged_ml_tfs_config
        if config_record
          config_record.config = merged
          config_record.save!
        else
          Config.ml_tfs = merged
        end
      end

      def trained_data
        @trained_data ||= Array(tfs_config[:trained_data]).filter_map(&:stringify_keys)
      end

      def training_issue_for_status
        TRAINING_ISSUE_BY_STATUS.fetch(@status) do
          raise ArgumentError, "TfsTrainingStatusService: Invalid training status: #{@status.inspect}"
        end
      end

      def build_trained_data_row(field)
        {
          'name' => field,
          'model_trained' => @status == PAYLOAD_STATUS[:success],
          'training_issue' => training_issue_for_status
        }
      end

      def add_or_replace_trained_data_row(field, new_row)
        idx = trained_data.index { |e| e['name'].to_s == field }
        idx ? trained_data[idx] = new_row : trained_data << new_row
      end

      def merged_ml_tfs_config
        tfs_config.merge(
          fields: tfs_config[:fields],
          eligible_fields: tfs_config[:eligible_fields],
          threshold: tfs_config[:threshold] || ::Freddy::CopilotConstants::TFS_DEFAULT_THRESHOLD,
          enabled: tfs_config[:enabled] || false,
          trained_data: trained_data
        )
      end
    end
  end
end

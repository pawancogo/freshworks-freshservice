# frozen_string_literal: true

module Freddy
  module Tfs
    class TicketFieldSuggestions
      def initialize(ticket:, account: Account.current)
        @ticket = ticket
        @account = account
      end

      def call
        @attrs = tfs_attrs
        return @attrs.merge(fields: {}) if skip_fetch?

        return filter_fields if enabled_field_names.blank?
        return filter_fields if predictions_present?

        @attrs = fetch_and_update_predictions!
        filter_fields
      end

      private

      def tfs_attrs
        @tfs_attrs ||= (@ticket.ml_tfs_attributes || {}).with_indifferent_access
      end

      def skip_fetch?
        tfs_attrs.key?(:show_predicted) && !tfs_attrs[:show_predicted]
      end

      def filter_fields
        fields = @attrs[:fields]
        filter_names = enabled_field_names

        return @attrs.merge(fields: {}) if fields.blank? || filter_names.blank?

        @attrs[:fields] = fields.select do |k, _|
          filter_names.include?(k.to_s)
        end

        @attrs
      end

      def ml_tfs_config
        @ml_tfs_config ||= Config.ml_tfs_config
      end

      def enabled_field_names
        @enabled_field_names ||= Array(ml_tfs_config&.dig(:fields)).map(&:to_s)
      end

      def predictions_present?
        cached = (tfs_attrs[:fields] || {}).keys.map(&:to_s)
        (enabled_field_names - cached).empty?
      end

      def fetch_and_update_predictions!
        predictions = Predict.new(ticket: @ticket, account: @account).call
        new_attrs = tfs_attrs.merge(show_predicted: true, fields: predictions)
        @ticket.schema_less_ticket.update_columns(text_tc04: new_attrs)
        new_attrs
      end
    end
  end
end

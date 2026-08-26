# frozen_string_literal: true
module Freddy
  module Instrumentation
    class SingleClickCopilotAssignmentMetricHandler
      include Freddy::FreddyCopilotMetricsConcern

      EVENT_TYPES = %w[banner_shown banner_cancelled slider_opened license_growth assign_license_clicked admin_email_sent].freeze
      VALID_SOURCES = %w[banner freddy_page email].freeze

      def initialize(params:)
        @params = params.with_indifferent_access
        @user = User.current
      end

      def call
        return unless valid_event_type?
        log_copilot_metrics(event_type: @params[:event_type], context_type: "single_click_copilot_license_assignment", extra_params: event_payload)
      end

      private

      def valid_event_type?
        EVENT_TYPES.include?(@params[:event_type])
      end

      def event_payload
        @event_payload ||= base_attributes.merge(event_attributes).compact
      end

      def base_attributes
        {
          account_id: Account.current&.id,
          user_id: @user&.id,
          timestamp: Time.current.iso8601
        }
      end

      def event_attributes
        case @params[:event_type]
        when 'slider_opened'
          { source: extract_source }
        when 'license_growth'
          license_growth_attributes
        when 'assign_license_clicked'
          assign_license_clicked_attributes
        when 'admin_email_sent'
          admin_email_sent_attributes
        else
          {}
        end
      end

      def license_growth_attributes
        attributes = {}
        attributes[:old_license_count] = @params[:old_license_count] if @params[:old_license_count]
        attributes[:assigned_license_count] = @params[:assigned_license_count] if @params[:assigned_license_count]
        attributes
      end

      def assign_license_clicked_attributes
        attributes = {}
        attributes[:agent_selection_modified] = @params[:agent_selection_modified] unless @params[:agent_selection_modified].nil?
        attributes[:initial_agent_ids] = extract_agent_ids(:initial_agent_ids)
        attributes[:selected_agent_ids] = extract_agent_ids(:selected_agent_ids)
        attributes
      end

      def extract_source
        source = @params[:source]
        return source if VALID_SOURCES.include?(source)
        nil
      end

      def extract_agent_ids(key)
        ids = @params[key]
        return ids if ids.is_a?(Array)
        []
      end

      def admin_email_sent_attributes
        {
          admin_ids: @params[:admin_ids] ? extract_admin_ids : nil,
          low_metrics: @params[:low_metrics]
        }.compact
      end

      def extract_admin_ids
        ids = @params[:admin_ids]
        ids.is_a?(Array) ? ids : []
      end
    end
  end
end

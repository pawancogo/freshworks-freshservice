# frozen_string_literal: true

module Ticket
  module PostIncidentReport
    module ActivityTransformer
      private

      # Constants for payload types related to post-incident reports.
      POST_INCIDENT_REPORT_PAYLOAD_TYPES = %w(post_incident_report_create post_incident_report_update post_incident_report_destroy).freeze

      private_constant :POST_INCIDENT_REPORT_PAYLOAD_TYPES

      # Transforms a post-incident report activity.
      #
      # @param activity [Hash] The activity data.
      # @return [Hash] The transformed activity data.
      def post_incident_report_activity_transformer(activity)
        actor = transform_actor(activity)
        safe_send(activity.dig(:payload_type), actor, activity)
      end

      # Transforms a post-incident report creation activity.
      #
      # @param actor [Hash] The actor performing the activity.
      # @param activity [Hash] The activity data.
      # @return [Hash] The transformed activity data.
      def post_incident_report_create(actor, activity)
        activity_properties = activity.dig(:content, :properties)
        activity_event_info = activity.dig(:content, :event_info)
        # We need to truncate the subject to display 50 characters.
        # We're providing the separator option to truncate the by identifying spaces so that they provide some meaning.
        #
        # Example with separator
        # 'Once upon a time in a world far far away'.truncate(10, separator: ' ') => "Once..."
        #
        # Example without separator
        # 'Once upon a time in a world far far away'.truncate(10)  => "Once up..."
        subject = activity_properties.dig(:subject).truncate(50, separator: ' ')
        display_id = activity_properties.dig(:display_id)
        ticket_display_id = activity_event_info.dig(:ticket_display_id)
        if show_pir_link?(display_id)
          link = generate_pir_link(ticket_display_id, subject, display_id)
          content = I18n.t('ticket_activities.post_incident_report.create', content: link)
        else
          content = I18n.t('ticket_activities.post_incident_report.create', content: "#{subject}(#PIR-#{display_id})")
        end
        { content: content, sub_contents: nil, actor: actor }
      end

      # Transforms a post-incident report update activity.
      #
      # @param actor [Hash] The actor performing the activity.
      # @param activity [Hash] The activity data.
      # @return [Hash] The transformed activity data.
      def post_incident_report_update(actor, activity)
        activity_properties = activity.dig(:content, :properties)
        activity_event_info = activity.dig(:content, :event_info)
        activity_changes = activity.dig(:content, :changes, :model_changes)&.with_indifferent_access

        # Check for PIR sharers changes - these are always standalone events (separate API)
        # and should be displayed as main content, not sub_content
        pir_sharers_data = activity_changes&.dig(:pir_sharers)
        if pir_sharers_data.present?
          pir_display_id = activity_properties.dig(:display_id)
          return transform_pir_sharers_as_main_content(actor, pir_sharers_data, pir_display_id)
        end

        # Standard PIR update logic (non-sharer changes)
        # We need to truncate the subject to display 50 characters.
        # We're providing the separator option to truncate the by identifying spaces so that they provide some meaning.
        #
        # Example with separator
        # 'Once upon a time in a world far far away'.truncate(10, separator: ' ') => "Once..."
        #
        # Example without separator
        # 'Once upon a time in a world far far away'.truncate(10)  => "Once up..."
        subject = activity_properties.dig(:subject).truncate(50, separator: ' ')
        display_id = activity_properties.dig(:display_id)
        ticket_display_id = activity_event_info.dig(:ticket_display_id)
        if show_pir_link?(display_id)
          link = generate_pir_link(ticket_display_id, subject, display_id)
          content = I18n.t('ticket_activities.post_incident_report.update', content: link)
        else
          content = I18n.t('ticket_activities.post_incident_report.update', content: "#{subject}(#PIR-#{display_id})")
        end
        sub_contents = []
        sub_contents << I18n.t('ticket_activities.post_incident_report.sub_content.status_change', status: activity_properties.dig(:state, :name)) if activity_changes&.dig(:state)
        sub_contents << I18n.t('ticket_activities.post_incident_report.sub_content.subject_updated') if activity_changes&.dig(:subject)
        sub_contents << I18n.t('ticket_activities.post_incident_report.sub_content.approval_status_change', approval_status: activity_properties.dig(:approval_status, :name)) if activity_changes&.dig(:approval_status)
        { content: content, sub_contents: sub_contents, actor: actor }
      end

      # Transforms PIR sharers changes into main content activity
      # Share/revoke APIs are separate from PIR update APIs, so pir_sharers is always the only change
      #
      # @param actor [Hash] The actor performing the activity
      # @param pir_sharers [Hash] The pir_sharers changes hash
      # @param pir_display_id [Integer] The PIR display ID for error logging
      # @return [Hash] The transformed activity with main content
      def transform_pir_sharers_as_main_content(actor, pir_sharers, pir_display_id = nil)
        pir_sharers = pir_sharers.with_indifferent_access

        # Auto-revoke: System actor, "all recipients" message
        if pir_sharers[:auto_revoked]
          return {
            content: I18n.t('ticket_activities.post_incident_report.pir_access_revoked_all'),
            sub_contents: nil,
            actor: { name: 'System', type: 'system' }
          }
        end

        # Revoke-all (manual): User actor, "all recipients" message
        if pir_sharers[:revoke_all]
          return {
            content: I18n.t('ticket_activities.post_incident_report.pir_access_revoked_all'),
            sub_contents: nil,
            actor: actor
          }
        end

        # Share: Show names with overflow
        if pir_sharers[:added].present?
          names = format_sharer_names_with_overflow(pir_sharers[:added])
          return {
            content: I18n.t('ticket_activities.post_incident_report.pir_shared', content: names),
            sub_contents: nil,
            actor: actor
          }
        end

        # Revoke (individual): Show names with overflow
        if pir_sharers[:removed].present?
          names = format_sharer_names_with_overflow(pir_sharers[:removed])
          return {
            content: I18n.t('ticket_activities.post_incident_report.pir_access_revoked', content: names),
            sub_contents: nil,
            actor: actor
          }
        end

        # Fallback - shouldn't happen but return nil content if no recognized action
        { content: nil, sub_contents: nil, actor: actor }
      rescue => e
        Rails.logger.error(
          "PIR Sharers Activity Transform Error | PIR Display ID: #{pir_display_id} | " \
          "Error: #{e.message} | Backtrace: #{e.backtrace.first(5).join("\n")}"
        )
        { content: nil, sub_contents: nil, actor: actor }
      end

      # Formats sharer names for display with overflow
      # Format: "David, Thomas, Clark and 40 more"
      #
      # @param sharers [Array<Hash>] Array of sharer hashes with :id and :name keys
      # @return [String] Formatted string of names
      def format_sharer_names_with_overflow(sharers)
        names = sharers.filter_map { |s| s.with_indifferent_access[:name] }
        max_display = Constants::MAX_SHARER_NAMES_DISPLAY
        return names.join(', ') if names.size <= max_display

        displayed = names.first(max_display).join(', ')
        remaining = names.size - max_display
        "#{displayed} and #{remaining} more"
      end

      # Transforms a post-incident report deletion activity.
      #
      # @param actor [Hash] The actor performing the activity.
      # @param activity [Hash] The activity data.
      # @return [Hash] The transformed activity data.
      def post_incident_report_destroy(actor, activity)
        activity_properties = activity.dig(:content, :properties)
        # We need to truncate the subject to display 50 characters.
        # We're providing the separator option to truncate the by identifying spaces so that they provide some meaning.
        #
        # Example with separator
        # 'Once upon a time in a world far far away'.truncate(10, separator: ' ') => "Once..."
        #
        # Example without separator
        # 'Once upon a time in a world far far away'.truncate(10)  => "Once up..."
        subject = activity_properties.dig(:subject).truncate(50, separator: ' ')
        display_id = activity_properties.dig(:display_id)
        content = I18n.t('ticket_activities.post_incident_report.destroy', content: "#{subject}(#PIR-#{display_id})")
        { content: content, sub_contents: nil, actor: actor }
      end

      # Generates a link to a post-incident report.
      #
      # @param ticket_display_id [Integer] The display ID of the ticket.
      # @param subject [String] The subject of the post-incident report.
      # @param display_id [Integer] The display ID of the post-incident report.
      # @return [String] The generated link.
      def generate_pir_link(ticket_display_id, subject, display_id)
        generate_link(type: :post_incident_report, subject: subject, ticket_display_id: ticket_display_id, display_id: display_id)
      end

      # Determines if a Post-Incident Report (PIR) link can be displayed as a link.
      # The link can be displayed if the account has the 'major_incident' feature
      # and a Post-Incident Report with the specified 'display_id' exists.
      #
      # @param display_id [Integer] The display ID of the post-incident report.
      # @return [Boolean] True if the PIR link can be displayed, false otherwise.
      def show_pir_link?(display_id)
        # Checking for MI feature to handle downgrade scenarios where MI ticket is in trash and feature is not available,
        # hence we cannot access the PIR.
        Account.current.features_included?(:major_incident) && Account.current.post_incident_reports.exists?(display_id: display_id)
      end
    end
  end
end

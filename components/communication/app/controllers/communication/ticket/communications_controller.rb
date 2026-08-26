# frozen_string_literal: true
module Communication
  module Ticket
    # This controller handles communication-related actions for tickets,
    # and should consume all methods from the base controller.
    # Privileges can be associated at the resource level using these controllers.
    class CommunicationsController < BaseController
      include RestrictPlaceholdersMethods

      before_action :validate_restricted_placeholders, only: [:create, :preview], unless: -> { Account.current.old_sandbox? }
      private

      # TODO: move to validation file
      def validate_feature
        flag, feature = false, nil
        case @channel_type
        when 'zoom'
          flag, feature = Account.current.zoom_integration?, :zoom_integration
        when 'email'
          flag, feature = Account.current.features_included?(:major_incident), :major_incident
        end
        render_request_error(:require_feature, 403, feature: feature) unless flag
      end

      def validate_restricted_placeholders
        return if params[:message].nil?
        email_subject = params[:message]
        placeholder_validation = validate_placeholders(email_subject)
        return unless placeholder_validation
        render_errors({ message: 'invalid message in request', code: :bad_request })
      end

      def ticket_module?
        params[:module_type] == Communication::Constants::TICKETS_MODULE_TYPE
      end

      # TODO: Move channel type validation to a separate concern or service
      # TODO: Add localized error messages
      def validate_module_object
        return render_errors({ module_type: 'Not a valid module type' }) unless ticket_module?
        return render_errors({ ticket: :cannot_perform_action_on_deleted_ticket }) if @module_object.deleted?

        case @channel_type
        when EMAIL_CHANNEL_TYPE
          return render_errors({ ticket: 'Ticket is not of major incident type'}) unless @module_object.major_incident?
        when ZOOM_CHANNEL_TYPE
          return render_errors({ ticket: 'Ticket is not of incident or major incident type'}) unless @module_object.incident? || @module_object.major_incident?
        end
      end

      def transform_payload
        # We had to remove few unnecessary fields from the payload in the public API.
        # This method is used to transform the payload into one that is similar to the private API specification
        # so that the validation and processing can be done without any major change.
        case @channel_type
        when ZOOM_CHANNEL_TYPE
          return render_errors({ channels: 'invalid payload' }) if params[cname]&.delete(:type).blank?
        when EMAIL_CHANNEL_TYPE
          transform_email_payload
        end
      end

      def transform_email_payload
        # Step 1: Validate email payload requirements
        return unless validate_email_payload_requirements

        # Step 2: Parse JSON notifiers if needed (for multipart form-data)
        if should_parse_json_notifiers?
          return unless parse_json_notifiers
        end

        # Step 3: Build attachments if present (only for multipart form-data)
        build_attachments if should_build_attachments?

        # Step 4: Validate and return early if needed
        return render_errors({ channels: 'invalid payload' }) if params[cname][:channels].present?

        # Step 5: Transform the payload structure
        # The channels array and channel_type is removed in the incoming request payload.
        # We are adding the channel_type and notifiers to the params[cname] here to make it compatible with the
        # existing validation and processing logic.
        notifiers = params[cname].delete(:notifiers) || []
        channel_payload = {
          channel_type: EMAIL_CHANNEL_TYPE,
          notifiers: notifiers
        }

        params[cname].delete(:type)
        params[cname][:channels] = [channel_payload]
      end

      def validate_email_payload_requirements
        # Validate attachments are only sent with multipart form-data
        if params[cname]&.dig(:attachments)&.present? && !multipart_form?
          render_errors({ attachments: 'Attachments are only supported with multipart/form-data content type' })
          return false
        end
        true
      end

      def should_parse_json_notifiers?
        multipart_form? && params[cname]&.dig(:notifiers)&.present?
      end

      # Email-specific preprocessing methods
      def parse_json_notifiers
        params[cname][:notifiers] = JSON.parse(params[cname][:notifiers])
        true
      rescue JSON::ParserError => e
        Rails.logger.error("JSON parsing error in parse_json_notifiers for account #{Account.current.id}, ticket_id: #{params[:module_id]}: #{e.message} | Invalid notifiers JSON: #{params[cname][:notifiers]}")
        render_errors({ notifiers: 'Invalid JSON format' })
        false
      end

      def should_build_attachments?
        multipart_form? && params[cname]&.dig(:attachments)&.present?
      end

      def build_attachments
        # Handle multipart file uploads similar to tickets controller
        attachments_array = Array(params[cname].delete(:attachments))
        params[cname][:attachments] = attachments_array.map { |att| { resource: att } }
      end

      def multipart_form?
        request.content_mime_type.ref == :multipart_form
      end
    end
  end
end

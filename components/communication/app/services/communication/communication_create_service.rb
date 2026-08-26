# frozen_string_literal: true

module Communication
  class CommunicationCreateService < ApplicationService
    include EmberCloudFilesHelper
    include CloudFilesHelper
    include Constants

    def initialize(args)
      @params = args[:params]
      @validator = CommunicationValidation.new(args[:params])
      @delegator = CommunicationDelegator.new(args[:params])
    end

    def call
      return build_response(success_status: false, item: validator, error_options_present: true) unless validator.valid?
      return build_response(success_status: false, item: delegator, error_options_present: true) unless Sharding.run_on_replica { delegator.valid? }

      set_object_record
      validate_object_record
      return build_response(success_status: false, item: validator, error_options_present: true) if validator.errors.any?

      build_communication
      # Check for any validation errors that occurred during build_communication (e.g., attachment size limit)
      return build_response(success_status: false, item: validator, error_options_present: true) if validator.errors.any?

      if item.save
        store_message_to_s3
        build_response(success_status: true, item: item, error_options_present: false)
      else
        build_response(success_status: false, item: item, error_options_present: false)
      end
    end

    private

    attr_reader :params, :item, :validator, :object_record, :delegator

    def build_communication_record
      @item = current_account.communications.build(communication_build_params)
    end

    def build_communication_associations
      # message is not db level attribute of communication as it needs be saved in s3 only after successful db write
      # we are assigning here explicitly to get the memoized response from model class while processing preview/s3-storage/blueprinter etc.
      item.message = parse_template(template: params[:message])
      associate_attachments(params[:attachments]) if params[:attachments].present?
      associate_shared_attachments(params[:shared_attachments]) if params[:shared_attachments].present?
    end

    def build_communication_channels
      channel = params[:channels].first
      communication_channel_params = { channel_type: channel[:channel_type], notifiers: channel[:notifiers].as_json, workspace_id: item.workspace_id }
      item.communication_channels.build(communication_channel_params)
    end

    def communication_sender_id
      # When params[:sender_id] is available, we use it to set as the communication's sender_id.
      # In case, we don't get sender_id from params, we'll use the sender_email and get the user based on the email inside the delegator and use it as the communication's sender_id
      # In the case where there's no sender_email and sender_id in the params, we'll return null and the model validation will prevent the communication from being saved.
      params[:sender_id] || delegator.current_context_user&.id
    end

    def placeholder_hash
      { params[:object_type].singularize => object_record, 'service_desk_name' => current_account.portal_name }
    end

    def parse_template(template:)
      Helpdesk::HtmlSanitizer.clean(Liquid::TemplateWrapper.parse(template).render(placeholder_hash))
    end

    def build_response(success_status:, item:, error_options_present:)
      CommunicationResponse.new(success_status, item, error_options_present)
    end

    def communication_build_params
      build_params = params.slice(*COMMUNICATION_CREATE_PARAMS)
      build_params[:workspace_id] = object_record.workspace_id
      build_params[:sender_id] = communication_sender_id
      build_params
    end

    def store_message_to_s3
      CloudAdapter::Storage.store(item.s3_msg_path, JSON.generate({ msg: item.message }), S3_CONFIG[:communications_bucket])
    end

    def validate_object_record
      communication_count = object_record.communications.count if object_record
      max_count_error_msg = "You have reached the maximum limit of sending #{MAX_COMMUNICATIONS_COUNT} emails per #{params[:object_type].singularize}."
      validator.errors.add(:object_record, max_count_error_msg) if object_record && (communication_count >= MAX_COMMUNICATIONS_COUNT)
    end

    def set_object_record
      @object_record ||= begin
        record = current_account.public_send(params[:object_type]).find_by(display_id: params[:object_id])
        validator.errors.add(:object_record, "#{params[:object_type].singularize} with id #{params[:object_id]} not found") if record.nil?
        record
      end
    end

    def build_communication
      build_communication_record
      build_communication_associations
      build_communication_channels

      # Handle attachments for public API
      # build_normal_attachments(item, params[:attachments]) if params[:public_api] && params[:attachments].present?
      return unless params[:public_api] && params[:attachments].present?
        begin
          build_normal_attachments(item, params[:attachments])
        rescue HelpdeskExceptions::AttachmentLimitException => e
          # Convert exception to validation error with proper error format
          validator.errors.add(:attachments, :invalid_size, message: e.message)

          # Add error options for structured API response
          validator.error_options ||= {}
          validator.error_options[:attachments] ||= {}
          validator.error_options[:attachments].merge!(
            code: :invalid_size,
            message: e.message
          )
          return
        end

    end
  end
end

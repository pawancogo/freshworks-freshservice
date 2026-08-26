# frozen_string_literal: true

module Ticket
  class CommunicationsController < Ticket::ApplicationController
    include Ticket::TicketConcern
    include Redis::TicketsRedis
    include Redis::RedisKeys
    include ClosureRulesErrorsHelper
    include BusinessRules::ExecControllerMethods
    include ArchivalConcern
    include StrongParams::Ticket
    include Helpdesk::Utils::LocaleMethods
    include EmberCloudFilesHelper
    include Communication::CommunicationTranscriptExists

    before_action :access_denied_if_public_api, only: [:create_communication_note]
    before_action :set_params, only: [:create_communication_note]
    before_action :permit_communication_params, only: [:create_communication_note]
    before_action :validate_params, only: [:create_communication_note]
    skip_before_action :load_object, only: [:create_communication_note]
    before_action :communication_artifact_exists?, only: [:create_communication_note]
    before_action :build_communication_note_body, only: [:create_communication_note]

    def create_communication_note
      create_note
      render_view(blueprint, @item, 200, { view: :private_api_show, root: :communication }, false)
    end

    def communication_artifact_exists?
      communication_transcript_exists?
    end

    def build_communication_note_body
      build_communication_body
    end

    def build_communication_body
      params[cname][:body] = default_body_content if params[cname][:body].blank?
      params[cname][:body_html] = params[cname][:body]
    end

    private

    def default_body_content
      Ticket::CommunicationNotesConstants::COMMUNICATION_CHANNEL_DEFAULT_ZOOM_ATTACHMENTS
    end

    def access_denied_if_public_api
      access_denied unless private_api?
    end

    def blueprint
      ::Ticket::NoteBlueprint
    end

    def create_note
      associate_communication_artifacts
      @item = @ticket.notes.build
      assign_user
      associate_attachments
      set_note_attributes
      @item.save_note
    end

    def validatable_workspace_id
      Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    end

    def permit_communication_params
      fields = Ticket::CommunicationNotesConstants::CREATE_FIELDS
      params[cname].permit(*fields)
    end

    def validate_params
      @communication_notes_validation = Ticket::CommunicationNotesValidation.new(params[cname], @item, string_request_params?, action_name)
      render_errors @communication_notes_validation.errors, @communication_notes_validation.error_options unless @communication_notes_validation.valid?
    end

    def set_params
      set_module_params
      set_note_body_params
      set_note_type_based_on_action_type
    end

    def set_note_body_params
      params[cname][:body] = params[:body]
      params[cname][:note_text] = params[:note_text]
      params[cname][:notify_emails] = params[:notify_emails]
      ParamsHelper.assign_and_clean_params({ notify_emails: :to_emails }, params[cname])
    end

    def set_module_params
      params[cname][:module_id] = params[:id]
      params[cname][:communication_id] = params.dig(:communication, :id)
      params[cname][:private] = params[:private]
    end

    def set_note_type_based_on_action_type
      params[cname][:note_action_type] = params[:note_action_type]
      if params[cname][:note_action_type] == 'COMMUNICATION_NOTE'
        params[cname][:type] = Ticket::CommunicationNotesConstants::COMMUNICATION_CHANNEL_META_INFO_TRANSCRIPTS.to_s
      elsif params[cname][:note_action_type] == 'COMMUNICATION_SUMMARY'
        params[cname][:type] = Ticket::CommunicationNotesConstants::COMMUNICATION_CHANNEL_META_INFO_SUMMARY.to_s
      end
    end

    def associate_communication_artifacts
      @shared_attachment_ids ||= []
      @communication_artifacts.each do |artifact|
        shared_attachments = Helpdesk::SharedAttachment.where(
          shared_attachable_type: 'Communication::CommunicationArtifact',
          shared_attachable_id: artifact.id
        )
        shared_attachments.each do |shared_attachment|
          @shared_attachment_ids << shared_attachment.attachment_id
        end
      end
      @shared_attachment_ids
    end

    def assign_user
      @item.user = @user || api_current_user
    end

    def associate_attachments
      associate_shared_attachments(@shared_attachment_ids) if @shared_attachment_ids.present?
      @item.attachments = @item.attachments
      @item.inline_attachments = @item.inline_attachments
    end

    def set_note_attributes
      @item.ms_note = false
      @item.source = 2
      @item.private = params[:private]
      @item.note_body_attributes = { body: params[cname][:body], body_html: params[cname][:body_html] }
      @item.to_emails = params[cname][:to_emails].map { |e| extract_email(e) }.uniq
    end
  end
end

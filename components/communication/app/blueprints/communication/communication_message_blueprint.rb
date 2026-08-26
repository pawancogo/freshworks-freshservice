# frozen_string_literal: true

module Communication
  class CommunicationMessageBlueprint < ApplicationBlueprint
    view :skeleton do
      fields :workspace_id, :object_id, :object_type, :sender_id, :sender_email, :subject
    end

    # email-channel views
    view :email_index do
      include_view :skeleton
      association :communication_channels, view: :association_view, blueprint: CommunicationChannelBlueprint
    end

    # Since it is 1-1 mapping between communication and channel, we can safely access the first channel
    view :email_index_public do
      include_view :skeleton
      excludes :sender_email, :workspace_id, :subject
      field :type do |_object, options|
        options[:channel_type]
      end
      field :meta_info do |object|
        { subject: object.subject }
      end
      field :notifiers do |communication|
        communication.communication_channels.first&.notifiers
      end
    end

    view :email_show_or_create do
      include_view :email_index
      field :message
      association :all_attachments, name: :attachments, view: :private_api, blueprint: Helpdesk::AttachmentBlueprint
    end

    view :email_show_or_create_public do
      include_view :email_index_public
      field :meta_info do |object|
        {
          subject: object.subject,
          message: object.message,
          attachments: Helpdesk::AttachmentBlueprint.render_as_hash(
            object.all_attachments,
            view: :associated_attachments
          )
        }
      end
    end

    view :zoom_create do
      include_view :skeleton
      association :communication_channels, view: :skeleton, blueprint: CommunicationChannelBlueprint
    end

    view :zoom_index do
      include_view :zoom_create
    end

    # Since it is 1-1 mapping between communication and channel, we can safely access the first channel
    view :zoom_public do
      include_view :skeleton
      excludes :sender_email, :workspace_id, :subject
      field :type do |_object, options|
        options[:channel_type]
      end
      field :notifiers do |communication|
        communication.communication_channels.first&.notifiers || []
      end
      field :meta_info do |communication|
        communication.communication_channels.first&.meta_info
      end
    end

    view :central_skeleton do
      field :object_type_hash, name: :object_type
    end

    view :central_associations do
      association :ticket, blueprint: ::Ticket::TicketBlueprint, view: :central_skeleton_lite
    end

    view :central_heavy_fields do
      association :communication_channels, blueprint: CommunicationChannelBlueprint, view: :central_skeleton_lite, name: :channel_communications
    end

    view :attachment_details do
      # Iterate through the list of attachments and render them canonical_url
      field :attachment_url, name: :attachment_url
      field :attachable_type, name: :attachable_type
      field :canonical_path
      field :canonical_url
      field :content_content_type, name: :content_type
      field :created_at
      field :content_file_name, name: :name
      field :attachable_id, name: :parent_id
      field :content_file_size, name: :size
      field :recording_start_time
      field :recording_end_time
      field :updated_at
      field :uploaded_by
      field :artifact_type
    end
  end
end

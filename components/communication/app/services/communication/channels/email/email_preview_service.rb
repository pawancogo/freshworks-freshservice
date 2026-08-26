# frozen_string_literal: true
module Communication
  module Channels
    module Email
      class EmailPreviewService < CommunicationCreateService
        # we need this extension to utilize send_with_sidekiq to pass this service in bg.
        extend Sidekiq::MessageSending

        def validate
          set_object_record if validator.valid?

          return CommunicationResponse.new(false, validator, true) if validator.errors.any?

          build_communication_record
          build_communication_associations
          if item.valid?
            CommunicationResponse.new(true, blueprinter_view, false)
          else
            CommunicationResponse.new(false, item, false)
          end
        end

        # call method will be called within bg via send_with_sidekiq from Sidekiq::MessageSending
        # since sidekiq will not able to deserialize AR object, we won't be able to fetch the associations.
        # so we want the associations and object build to go in bg as well.
        def call
          set_object_record
          build_communication_record
          build_communication_associations
          EmailDeliveryService.new(item).send_preview
        end

        private

        def build_communication_associations
          super
          item.subject = item.subject.prepend(preview_subject_prefix)
          # This code sets the association for sharable_attachments at the model build stage, allowing for email preview without needing to set the association at the database level
          item.attachments_sharable = current_account.attachments.where(id: params[:shared_attachments]) if params[:shared_attachments]
        end

        def preview_subject_prefix
          'Email Preview: '
        end

        def blueprinter_view
          CommunicationMessageBlueprint.render_as_hash(item, view: :email_show_or_create, root: :communications)
        end
      end
    end
  end
end

# frozen_string_literal: true
module Communication
  class CommunicationMessage < ApplicationRecord
    include ::UtilityConcerns::CentralService

    self.table_name = 'communications'

    # belongs to associations
    belongs_to_account
    belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :communications
    # associations here should be connected to the object_type attribute of the communication model.
    # please make changes in 'messagable' method to fetch the association easily based on the object_type attribute.
    belongs_to :ticket, class_name: 'Helpdesk::Ticket', primary_key: :display_id, foreign_key: :object_id, inverse_of: :communications

    # has_many associations
    has_many_attachments
    has_many :shared_attachments, as: :shared_attachable, class_name: 'Helpdesk::SharedAttachment', dependent: :destroy

    has_many :attachments_sharable, -> { where('helpdesk_attachments.account_id=helpdesk_shared_attachments.account_id') },
      through: :shared_attachments, source: :attachment

    has_many :communication_channels, foreign_key: :communication_id, inverse_of: :communication, dependent: :delete_all
    has_many :communication_artifacts, foreign_key: :communication_id, inverse_of: :communication, dependent: :destroy

    # validations
    validates :object_id, :object_type, :sender_id, presence: true, custom_numericality: { allow_nil: true, only_integer: true, greater_than: 0 }

    # sanitizations
    xss_sanitize only: [:subject], plain_sanitizer: :subject

    central_publishable central_target: :communication, blueprint: CommunicationMessageBlueprint

    attr_accessor :channels, :message

    enum object_type: { tickets: 1 }

    concerned_with :central_v2_methods
    include ::Communication::CommunicationMessage::CentralV2Methods

    # with this path structure we can pass prefix at different levels for bulk delete, ex: at acc_level, ws_level, object_type level etc.
    def s3_msg_path
      Constants.object_path(account_id: account_id, workspace_id: workspace_id, object_type: object_type, object_display_id: object_id, id: id)
    end

    # memoization will help in controller and bluprinter to avoid duplicate s3 reads.
    # users making use of this please make sure to purge the s3 data when corresponding parent associations get destroyed.
    def message
      @message ||= begin
        json_data = CloudAdapter::Storage.read(s3_msg_path, S3_CONFIG[:communications_bucket])
        parsed_data = JSON.parse(json_data)
        parsed_data['msg']
      end
    end

    # being used in blueprinter to render both shared and individual_attachments together
    def all_attachments
      shared_attachments = attachments_sharable
      individual_attachments = attachments
      shared_attachments + individual_attachments
    end

    # this will return the associated entity directly
    # for example if the object_type is tickets, it will fetch the associated ticket
    def messagable
      case object_type
      when 'tickets'
        ticket
        # add other cases for different object types if needed
      end
    end

    def object_type_hash
      {
        id: object_type_before_type_cast,
        name: object_type
      }
    end
  end
end

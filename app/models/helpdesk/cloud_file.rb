class Helpdesk::CloudFile < ApplicationRecord

  include ::UtilityConcerns::CentralService

  self.primary_key = :id

  belongs_to :droppable, :polymorphic => true
  belongs_to :application, :class_name => "Integrations::Application"

  STANDALONE_ATTACHMENT_TYPE = 'UserDraft'.freeze
  ACTIVITY_ATTACHABLE_TYPE = %w(Helpdesk::Ticket Catalog::RequestedItem).freeze

  self.table_name =  "helpdesk_dropboxes"

  belongs_to_account

  scope :standalone, -> { where(droppable_type: STANDALONE_ATTACHMENT_TYPE) }

  central_publishable blueprint: Helpdesk::CloudFileBlueprint, on: [:create, :destroy]

  def to_liquid
   @helpdesk_cloud_file_drop ||= Helpdesk::CloudFileDrop.new self
  end

  def serialize
    h( {:name => filename, :link => url, :provider => provider}.to_json )
  end

  def provider
    self.application.name
  end

  def provider_cdn_logo_url
    logo_file_name = AssetHelper.get_presigned_asset_file_name("#{application.name}_big.png")
    AssetHelper.cdn_url("assets/#{logo_file_name}", { host: Account.current.host, protocol: Account.current.url_protocol })
  end

  def filename
    read_attribute(:filename) || URI::DEFAULT_PARSER.unescape(url.split('/')[-1])
  end

  # We are using this method in blueprint to determine the accessibility level of an attachment.
  # Update this method if additional restrictions or conditions need to be applied.
  def accessible?
    return true unless self.class.eql?(Helpdesk::Attachment)
  end

  private

  CLOUD_FILE_PROVIDERS = ['dropbox']

  def collect_model_changes
      @collected_model_changes ||= (
        begin
          super()
          @central_changes.merge!({
            cloud_attachment: {
              attachments: {
                association_action => {
                  url: url,
                  name: filename
                }
              }
            }
          })
        rescue => e
          NewRelic::Agent.notice_error(e)
          @central_changes = nil
        end
      true
    )
  end

  def central_v2_target
    droppable.central_v2_target
  end

  def central_v2_operation
    :update
  end

  def push_to_central_v2?
    return false if (TicketConstants::TICKET_MODELS.include?(droppable_type) || TicketConstants::REQUESTED_ITEM_MODEL == droppable_type) && destroyed_by_association
    TicketConstants::HELPDESK_TICKET_MODEL == droppable_type || TicketConstants::REQUESTED_ITEM_MODEL == droppable_type
  end

  def push_to_central_v2
    collect_model_changes
    params = droppable.collect_properties_v2
    params[:central_changes][:model_changes] = @central_changes[:cloud_attachment]
    super(params)
  end

  def association_action
    @association_action ||= (transaction_include_any_action?([:destroy]) ? :removed : :added)
  end
end

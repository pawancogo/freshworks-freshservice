# frozen_string_literal: true

require 'base64'
require 'tempfile'

# Persistence helpers for specs that need Entity::Entity rows without the HTTP API
# (mirrors model spec create patterns).
#
# Requires Account.current when +workspace_ids+ or +email_domains+ are set (same as app services).
module EntityHelpers
  # 1x1 transparent GIF; valid for Paperclip image post-process without relying on optional fixtures.
  MINIMAL_ENTITY_LOGO_GIF_BYTES = Base64.decode64(
    'R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7'
  ).freeze

  # @param attributes [Hash] string or symbol keys:
  #   - :name [String, nil] unique name; random default if omitted
  #   - :status [Symbol] Entity status enum (default :draft)
  #   - :created_by [Integer, nil] user id; defaults to sample@freshservice.com
  #   - :email_domains [Array<String>, nil] if non-nil, assigns permissible domains before the entity's single save
  #   - :workspace_ids [Array<Integer>, nil] workspace display_ids; if non-nil, replaces subscriptions after save (same transaction)
  #   - :timezone [String, nil] stored in metadata when present
  #   - :language [String, nil] stored in metadata when present
  # @return [Entity::Entity]
  def create_test_entity(attributes = {})
    opts = attributes.to_h.symbolize_keys
    attrs = build_test_entity_record_attributes(opts)

    Entity::Entity.transaction do
      entity = Entity::Entity.new(attrs)
      entity.email_domains = opts[:email_domains] unless opts[:email_domains].nil?
      entity.save!

      replace_test_entity_workspaces!(entity, opts[:workspace_ids])

      entity.reload
    end
  end

  # Creates an entity with a persisted Paperclip logo attachment (same pattern as integration logo tests).
  #
  # @param account [Account, nil] attachment owner; defaults to +@account+ when included in an RSpec example
  # @return [Entity::Entity]
  def create_persisted_entity_with_logo(account: nil)
    entity = create_test_entity
    acct = account || @account
    tempfile = Tempfile.new(['entity_logo', '.gif'])
    begin
      tempfile.binmode
      tempfile.write(MINIMAL_ENTITY_LOGO_GIF_BYTES)
      tempfile.rewind
      upload = ActionDispatch::Http::UploadedFile.new(
        filename: 'logo.gif',
        tempfile: tempfile,
        type: 'image/gif'
      )
      acct.attachments.create!(
        content: upload,
        attachable: entity,
        description: 'entity_logo',
        skip_virus_detection: true
      )
      entity.reload
    ensure
      tempfile.close!
    end
    entity
  end

  private

  def build_test_entity_record_attributes(opts)
    meta = {}
    meta[:timezone] = opts[:timezone] if opts[:timezone]
    meta[:language] = opts[:language] if opts[:language]

    attrs = {
      name: opts[:name] || "#{Faker::Name.name} #{SecureRandom.hex(6)}",
      status: opts.fetch(:status, :draft),
      created_by: opts[:created_by] || default_test_entity_creator_id
    }
    attrs[:metadata] = meta if meta.present?
    attrs
  end

  def replace_test_entity_workspaces!(entity, workspace_ids)
    return if workspace_ids.nil?

    ok = ::ServiceObjects::Entity::WorkspaceEntities::Replace.call(
      entity: entity,
      workspace_ids: workspace_ids
    )
    raise "workspace entity replace failed for entity #{entity.display_id.inspect}" unless ok
  end

  def default_test_entity_creator_id
    User.find_by!(email: 'sample@freshservice.com').id
  end
end

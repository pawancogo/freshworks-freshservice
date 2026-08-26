# frozen_string_literal: true

# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
module Portal::Services
  class Cloner
    def initialize(original_portal)
      @original_portal = original_portal
    end

    def call
      handle_cloned_portal_save if cloned_portal.save
      cloned_portal
    end

    private

    def cloned_portal
      @_cloned_portal ||= @original_portal.dup.tap do |cloned|
        cloned.name = "Clone of #{@original_portal.name}"
        cloned.main_portal = false
        cloned.portal_url = Portal::PortalUrl::Generator.new(cloned).call
        cloned.ssl_enabled = true
        if @original_portal.login_config.present? && @original_portal.login_config.login_type_specific?
          cloned.build_login_config(
            account_id: cloned.account_id,
            login_type: @original_portal.login_config.login_type,
            login_configs: @original_portal.login_config.login_configs&.deep_dup
          )
        end
      end
    end

    def handle_cloned_portal_save
      assign_cloned_workspaces
      clone_portal_attachments
    end

    def assign_cloned_workspaces
      original_workspace_ids = @original_portal.workspaces.pluck(:display_id)
      cloned_portal.workspaces = original_workspace_ids if original_workspace_ids.present?
    end

    def clone_portal_attachments
      assign_cloned_icon(:logo, @original_portal.logo) if @original_portal.logo&.content.present?
      assign_cloned_icon(:fav_icon, @original_portal.fav_icon) if @original_portal.fav_icon&.content.present?
    end

    def assign_cloned_icon(field, source_attachment)
      return if source_attachment&.content.blank?

      content = begin
        binary = Paperclip.io_adapters.for(source_attachment.content).read
        binary = binary.dup.force_encoding(Encoding::BINARY)
        io = StringIO.new(binary)
        adapter = Paperclip::StringioAdapter.new(io)
        adapter.original_filename = source_attachment.content_file_name
        adapter
      rescue StandardError => e
        Rails.logger.error("Portal::Services::Cloner##{field}: failed to build assignable content from attachment: #{e.message}")
        nil
      end
      return if content.blank?
      cloned_portal.public_send(:"#{field}_attributes=", { content: content })
    end
  end
end

# frozen_string_literal: true

module PortalCustomization
  class ContentDownloader
    def initialize(params:)
      @params = params
    end

    def valid?
      @params[:portal_id].blank? || portal_by_id.present?
    end

    def call
      legacy_portal? ? legacy_content_download : versioned_content_download
    end

    private

    def portal_by_id
      Account.current.portals.find_by(id: @params[:portal_id])
    end

    def portal
      @_portal ||= (portal_by_id || Account.current.main_portal_from_cache)
    end

    def legacy_portal?
      !Account.current.portal_designer?
    end

    def legacy_content_download
      PortalCustomization::LegacyContentDownload.new(portal: portal).call
    end

    def versioned_content_download
      PortalCustomization::VersionContentDownload.new(portal: portal).call
    end
  end
end

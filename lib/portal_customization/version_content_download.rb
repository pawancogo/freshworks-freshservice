# frozen_string_literal: true

module PortalCustomization
  class VersionContentDownload
    def initialize(portal:)
      @portal = portal
      @zip_generator = ZipGenerator.new
    end

    def call
      customized_portal_version.each do |files, file_value|
        case files.to_sym
        when :pages, :template
          add_nested_files_in_zip(files)
        when :translations, :portal
          @zip_generator.add_file(files, file_value)
        end
      end
      @zip_generator.generate_zip
    end

    private

    def add_nested_files_in_zip(files)
      customized_portal_version[files].each do |file_name, file_content|
        @zip_generator.add_file(file_name, file_content)
      end
    end

    def customized_version_from_portal
      @portal.versions.find(@portal.version_id).content
    end

    def customized_portal_version
      @_customized_portal_version ||= Portal::Version::DEFAULT_VERSION[:content].deep_merge(customized_version_from_portal)
    end
  end
end

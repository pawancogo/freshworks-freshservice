# frozen_string_literal: true
class Current
  module AttachmentUrlExtension
    extend self
    def enable_url_extension!
      RequestStore[:url_extension] = true
    end

    def disable_url_extension!
      RequestStore[:url_extension] = nil
    end

    def url_extension_enabled?
      !!RequestStore[:url_extension]
    end
  end
end

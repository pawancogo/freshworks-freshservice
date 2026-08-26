# frozen_string_literal: true

module DocumentGenerator
  class StoragePathResolver
    attr_reader :requested_item

    DANGEROUS_PATH_CHARS = /[<>:"|?*;|\x00-\x1f\x7f]/ # Characters that are not allowed in file paths to prevent security issues

    def initialize(requested_item)
      @requested_item = requested_item
    end

    def resolve(storage_path)
      return nil if storage_path.nil?
      return '' if storage_path.blank?
      service_request = requested_item.service_request

      render_hash = {
        'ticket' => service_request
      }

      begin
        template = Liquid::Template.parse(storage_path)
        resolved_path = template.render(render_hash)
        sanitize_storage_path(resolved_path)
      rescue Liquid::SyntaxError, StandardError => e
        Rails.logger.warn("Failed to resolve storage path placeholders: #{e.message}")
        storage_path
      end
    end

    private

    def sanitize_storage_path(path)
      return '' if path.blank?
      Rails.logger.info("Sanitizing storage path: #{path}")
      sanitized = path.tr("\x00", '').strip # Remove null bytes and other control characters
      sanitized = sanitized.tr('\\', '/') # Normalize path separators to forward slashes
      sanitized = sanitized.gsub(%r{(?:^|/)\.\.(?:/|$)}, '/').gsub(%r{(?:^|/)\./}, '/') # Remove path traversal sequences (.. and .)
      sanitized = sanitized.sub(%r{^/+}, '') # Remove leading slashes to prevent absolute paths
      sanitized = sanitized.sub(%r{/+$}, '') # Remove trailing slashes
      sanitized = sanitized.squeeze('/') # Replace multiple consecutive slashes with single slash

      # Split into path components and sanitize each
      path_parts = sanitized.split('/')
      sanitized_parts = path_parts.map do |part|
        sanitize_path_component(part)
      end
      final_path = sanitized_parts.reject(&:empty?).join('/') # Remove empty parts and rejoin

      # Log if significant changes were made (potential injection attempt)
      Rails.logger.info("Storage path sanitized: original='#{path}', sanitized='#{final_path}'") if final_path != path.strip
      final_path
    end

    def sanitize_path_component(component)
      return '' if component.blank?
      sanitized = component.gsub(DANGEROUS_PATH_CHARS, '') # Remove dangerous characters
      sanitized = sanitized.strip # Trim whitespace
      sanitized = sanitized.gsub(/^\.+|\.+$/, '') # Remove dots from start/end to prevent hidden files or directory traversal
      sanitized
    end
  end
end

# frozen_string_literal: true
module InstanceManagementConcerns
  module ApiNameGenerator
    extend ActiveSupport::Concern

    API_NAME_MODULE_SEPARATOR = '::'
    API_NAME_INCREMENT_SEPARATOR = '__'
    API_NAME_CONCATENATOR = ':'

    NON_ASCII_NOT_ALLOWED_API_NAME_PATTERN = /[\p{P}\p{S}\s+\\]/
    ASCII_NOT_ALLOWED_API_NAME_PATTERN = /[^a-zA-Z0-9\-\_]+/
    NULL_BYTE_STRING = "\u0000"
    MAX_LIMIT = 230

    included do
      class_attribute :api_name_generator
    end

    module ClassMethods
      def populate_api_name(options = {})
        before_create :set_api_name, if: -> { respond_to?(:api_name) }
        before_create :set_created_user, if: -> { respond_to?(:created_by) }
        before_save :set_updated_user, if: -> { respond_to?(:updated_by) }
        self.api_name_generator = options[:api_name_generator]
      end

      def api_name_formator(api_name, separator: '_')
        return api_name if api_name.blank?
        api_name = api_name[0, MAX_LIMIT] if api_name.length > MAX_LIMIT

        regex = api_name.ascii_only? ? ASCII_NOT_ALLOWED_API_NAME_PATTERN : NON_ASCII_NOT_ALLOWED_API_NAME_PATTERN
        formatted_api_name = api_name.gsub(regex, separator)
        re_sep = Regexp.escape(separator)
        re_duplicate_separator = /#{re_sep}{2,}/
        re_leading_trailing_separator = /^#{re_sep}|#{re_sep}$/
        # No more than one of the separator in a row.
        formatted_api_name = formatted_api_name.gsub(re_duplicate_separator, separator)
        # Remove leading/trailing separator.
        formatted_api_name = formatted_api_name.gsub(re_leading_trailing_separator, ''.freeze)
        formatted_api_name.downcase!
        formatted_api_name.delete!(NULL_BYTE_STRING)
        formatted_api_name
      end
    end

    private

    def generate_api_name(base_api_name)
      return nil unless base_api_name
      api_name_exists = api_name_scoper.exists?(api_name: api_name)
      return unless api_name_exists
      api_name_pattern = "#{api_name}#{API_NAME_INCREMENT_SEPARATOR}".gsub('_', '\_')
      existing_name_count = api_name_scoper.where('api_name LIKE ?', "#{api_name_pattern}%").reorder(nil).order(id: :desc).limit(1).pluck(:api_name).first
      count = existing_name_count.blank? ? 1 : existing_name_count[/__([0-9a-fA-F]+)$/, 1].to_s.to_i(16) + 1
      self.api_name = "#{base_api_name}#{API_NAME_INCREMENT_SEPARATOR}#{count.to_s(16)}"
    end

    def api_name_scoper
      default_scope = self.class.where(account_id: account_id)
      ( respond_to?(:workspace_id) && workspace_id.present? ) ? default_scope.where(workspace_id: workspace_id) : default_scope
    end

    def set_api_name
      return if api_name.present?
      self.api_name = api_name_generator.call(self)
      generate_api_name(api_name)
    end

    def set_created_user
      self.created_by ||= User.current.try(:id)
    end

    def set_updated_user
      self.updated_by = User.current.try(:id)
    end

    def trim_api_name(attribute, length: 230)
      attribute[0, length]
    end
  end
end

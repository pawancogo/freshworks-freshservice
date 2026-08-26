# frozen_string_literal: true

module DocumentGenerator
  class StoragePathValidator
    include DocTemplate::Constants
    def validate_storage_path(storage_path)
      return Result.failure([Result::Error.new(code: :storage_path_blank, details: 'Storage path cannot be blank')]) if storage_path.blank?

      # Check for unsupported placeholders first
      unsupported_placeholders = find_unsupported_placeholders(storage_path)
      return Result.failure([Result::Error.new(code: :unsupported_placeholders, details: unsupported_placeholders.join(', '))]) if unsupported_placeholders.present?

      hard_coded_path = extract_hard_coded_path(storage_path)
      folder_names = hard_coded_path.split('/')
      invalid_chars = validate_folder_names(folder_names)
      return Result.success(storage_path) if invalid_chars.blank?
      Result.failure([Result::Error.new(code: :storage_path_restricted_characters, details: invalid_chars.join(', '))])
    end

    def sanitize_storage_path(storage_path)
      return storage_path if storage_path.blank?
      folder_names = storage_path.split('/')
      trimmed_folder_names = folder_names.map do |folder_name|
        trim_folder_name(folder_name)
      end
      trimmed_folder_names.join('/')
    end

    private

    def current_account
      Account.current
    end

    def find_unsupported_placeholders(storage_path)
      used_placeholders = extract_placeholders(storage_path)
      return [] if used_placeholders.empty?
      supported_expressions = get_supported_placeholder_expressions
      unsupported_placeholders = used_placeholders.reject { |placeholder| supported_expressions.include?(placeholder) }
      unsupported_placeholders.uniq
    end

    def extract_placeholders(storage_path)
      storage_path.scan(/\{\{[^}]+\}\}/).map(&:strip)
    end

    def get_supported_placeholder_expressions
      return @supported_expressions if defined?(@supported_expressions)
      placeholders_data = placeholders_for_document_storage_path
      @supported_expressions = extract_placeholder_values(placeholders_data)
    end

    def placeholders_for_document_storage_path
      ::PlaceholderUtils.get_placeholders_by_dom_type(dom_type: 'text')
    end

    def extract_placeholder_values(data)
      case data
      when Array
        data.flat_map { |item| extract_placeholder_values(item) }
      when Hash
        values = []
        values << data[:value] if data[:value]
        # Recursively search through all hash values
        data.each_value do |value|
          values.concat(extract_placeholder_values(value))
        end
        values
      else
        []
      end
    end

    def extract_hard_coded_path(storage_path)
      storage_path.gsub(/\{\{[^}]+\}\}/, '')
    end

    def trim_folder_name(folder_name)
      folder_name.strip
    end

    def validate_folder_names(folder_names)
      folder_names
        .map { |folder_name| find_invalid_characters_for_folder(folder_name) }
        .flatten
        .uniq
    end

    def find_invalid_characters_for_folder(folder_name)
      invalid_chars = []

      # Find forbidden characters like \ : ; * ? " < > |
      forbidden_chars = folder_name.scan(DocTemplate::Constants::RESTRICTED_STORAGE_FOLDER_NAMES_CHARS_REGEX)
      invalid_chars.concat(forbidden_chars)

      # Check for ~ or . at the beginning of folder name
      invalid_chars << "'#{folder_name[0]}' at the beginning of folder name" if folder_name.match?(/^[~.]/)

      # Check for ~ or . at the end of folder name
      invalid_chars << "'#{folder_name[-1]}' at the end of folder name" if folder_name.match?(/[~.]$/)

      invalid_chars
    end
  end
end

# frozen_string_literal: true

module ServiceCatalog
  module Translations
    module TranslationUtils
      def unescape_string(string)
        ::MultiLingual::BaseTranslation.unescape_string_value(string)
      end

      def unescape_hsh(hsh)
        hsh.transform_keys { |k| unescape_string(k) }
           .transform_values { |v| unescape_string(v) }
      end

      def field_choices_template(field)
        field.choices.each_with_object({}) { |choice, hash| hash[choice.value] = '' }
      end

      def populate_fld_chocies?(fld)
        (fld.dropdown? || fld.dependent? || fld.multi_select_dropdown?) && fld.choices.present?
      end

      def construct_content_field(fld)
        content_fld_hsh = { label: { "#{fld.field_options.dig('content_name')}" => ''}}
        content_fld_hsh[:content] = <<-HTML
		 #{CGI.unescapeHTML(fld.label)}
    HTML
        content_fld_hsh[:translated_content] = '' if content_fld_hsh[:content].present?
        content_fld_hsh
      end
    end
  end
end

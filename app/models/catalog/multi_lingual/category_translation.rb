# frozen_string_literal: true
module Catalog
  module MultiLingual
    class CategoryTranslation < ::MultiLingual::BaseTranslation

      attr_reader :workspace_id, :user_language

      def initialize(workspace_id, language: nil)
        @workspace_id = workspace_id
        @user_language = language
        super(entity_type: 'Catalog::Category')
        set_language_context if language.present?
      end

      def translate(category_name: name)
        translated_values[translated_category_formatted_name(category_name)].presence rescue nil
      end

      private

      # Category Name persisted in DB not consistent. Few were escaped & few weren't.
      def translated_category_formatted_name(category_name)
        ::MultiLingual::BaseTranslation.escape_string_value(::MultiLingual::BaseTranslation.unescape_string_value(category_name))
      end

      def set_translation_context
        @translation_context = scoper.where(workspace_id: workspace_id).first
      end

      def set_language_context
        @translation_context = language_scoper(user_language).where(workspace_id: workspace_id).first
      end
    end
  end
end

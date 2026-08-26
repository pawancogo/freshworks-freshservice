# frozen_string_literal: true

module ServiceObjects
  module Catalog
    class MoveCategoryActionValidator < ApplicationService
      include ::Catalog::HierarchicalInfo

      def initialize(category, new_category, children_count, children_max_relative_depth)
        @category = category
        @new_category = new_category
        @children_count = children_count
        @children_max_relative_depth = children_max_relative_depth
      end

      def call
        return OpenStruct.new(valid?: false, message: I18n.t('catalog.category.move_within_self')) if @category.id == @new_category&.id
        return OpenStruct.new(valid?: false, message: I18n.t('catalog.category.circular_ancestry', child_category: @new_category.name, parent_category: @category.name)) if circular_ancestry?
        return OpenStruct.new(valid?: false, message: I18n.t('catalog.category.move_depth_exceeded', max_depth: max_allowed_depth + 1)) if hierarchy_depth_exceeded?

        OpenStruct.new(valid?: true, message: 'Valid move operation')
      end

      private

      def hierarchy_depth_exceeded?
        possible_new_depth = @new_category ? @new_category.depth + 1 : 0
        total_depth        = possible_new_depth + @children_max_relative_depth
        total_depth > max_allowed_depth
      end

      def circular_ancestry?
        return false unless @new_category
        @new_category.path_ids.include?(@category.id)
      end

      def max_allowed_depth
        ::Catalog::Category::CATEGORY_HIERARCHY_MAX_LEVEL - 1
      end
    end
  end
end

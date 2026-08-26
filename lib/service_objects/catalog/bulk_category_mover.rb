# frozen_string_literal: true

module ServiceObjects
  module Catalog
    class BulkCategoryMover < ApplicationService
      def initialize(params)
        catalog_params     = params[:catalog_category] || {}
        # example format of catalog params
        # "name" => "root 1", "description" => "desc 1", "category_id" => "240702", "new_category_id" => "240703"
        @category_id       = catalog_params[:category_id]
        @new_parent_category_id = catalog_params[:new_category_id]
        @new_name = catalog_params[:name]
        @new_description = catalog_params[:description]
        @current_user_id   = ::User.current.id
      end

      def call
        validation_error = validate_preconditions
        return failure( validation_error) if validation_error

        existing_parent_id = category.get_parent_id_from_ancestry.to_s

        update_error = update_category_attributes
        return failure(update_error) if update_error

        return success(I18n.t('catalog.category.service_category_updated')) if existing_parent_id == new_parent_category_id

        validate_and_move
      end

      private

      attr_reader :category, :new_category, :children_count, :children_max_relative_depth,
                  :category_id, :new_parent_category_id, :current_user_id, :new_name, :new_description

      def validate_preconditions
        return 'Category move with parent_id is not allowed when portal customization is enabled' if new_parent_category_id.present? && ::Account.current.portal_category_customization_enabled?
        return 'Category move with parent_id is not allowed as using legacy support portal' if new_parent_category_id.present? && !::Account.current.support_v2?
        return 'Invalid category provided' unless load_categories
        nil
      end

      def update_category_attributes
        changed_params = build_changed_params
        return nil if changed_params.empty?

        update_status = category.update(changed_params)
        update_status ? nil : category.errors.full_messages.first
      end

      def build_changed_params
        changed_params = {}
        changed_params[:name] = new_name if new_name != category.name
        changed_params[:description] = new_description if new_description != category.description
        changed_params
      end

      def validate_and_move
        validation_result = validate_move
        return failure(validation_result.message) unless validation_result.valid?

        move_in_background? ? enqueue_move : move_synchronously
      end

      def load_categories
        @category = Workspace.current.catalog_categories.find_by(id: category_id)
        return false unless category

        @new_category = Workspace.current.catalog_categories.find_by(id: new_parent_category_id) if new_parent_category_id.present?
        @children_count = category.descendants.size
        @children_max_relative_depth = find_max_relative_depth
        true
      end

      def find_max_relative_depth
        max_child_depth = category.descendants.maximum(:ancestry_depth) || 0
        return max_child_depth if category.depth.zero?
        max_child_depth - category.depth
      end

      def validate_move
        validator.call
      end

      def validator
        @validator ||= ServiceObjects::Catalog::MoveCategoryActionValidator.new(
          category, new_category, children_count, children_max_relative_depth
        )
      end

      def move_in_background?
        children_count >= ::Catalog::Category::CATEGORY_MOVE_LIMIT
      end

      def set_redis_key
        BaseRedis.set_key(redis_key, true)
      end

      def redis_key
        ::Itil::RedisKeys::CATALOG_CATEGORY_MOVE % {account_id: Account.current.id, workspace_id: Workspace.current.id}
      end

      def enqueue_move
        SidekiqWorker.enqueue(::Catalog::CategoryHierarchyMoveWorker, build_move_params)
        set_redis_key
        success(I18n.t('catalog.category.bulk_update.bg_message'))
      end

      def move_synchronously
        result = ::Catalog::CategoryHierarchyMover.new(build_move_params).perform
        result ? success(I18n.t('catalog.category.service_category_updated')) :
                 failure(I18n.t('catalog.category.bulk_update.failed'))
      end

      def build_move_params
        {
          current_category: category.id,
          new_category:     new_category&.id,
          workspace_id:     new_category&.workspace_id || category.workspace_id,
          current_user_id:  current_user_id
        }
      end

      def success(message)
        { success: true, message: message }
      end

      def failure(message)
        # { success: false, message: message, category_name: category&.name, category_id: category&.id}
        { success: false, message: message}
      end
    end
  end
end

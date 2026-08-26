# frozen_string_literal: true

module Seeds
  module Account
    module Itsm
      class Solutions < Seeds::BaseFixture
        def seed
          language = current_account.language

          default_category = current_account.solution_categories.find_by(name: I18n.t('default_category', locale: language))
          if default_category.blank?
            default_category = Solution::Category.seed(:account_id, :is_default, true) do |category|
              category.account_id = current_account.id
              category.name = I18n.t('default_category', locale: language)
              category.description = I18n.t('default_category_description', full_domain: current_account.kbase_email, locale: language)
              category.is_default = true
              category.workspace_id = ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
            end
          end

          Solution::Folder.seed(:category_id, :name) do |folder|
            folder.account_id = current_account.id
            folder.category_id = default_category.id
            folder.name = I18n.t('default_folder', locale: language)
            folder.visibility = Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:agents],
              folder.is_default = true
            folder.workspace_id = ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          end
        end
      end
    end
  end
end

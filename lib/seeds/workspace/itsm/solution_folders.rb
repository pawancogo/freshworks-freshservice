# frozen_string_literal: true

module Seeds
  module Workspace
    module Itsm
      class SolutionFolders < Seeds::BaseFixture
        include Seeds::Helper::SolutionConstants
        def seed
          template_type = current_ws_template_type

          send("seed_#{template_type}_solution_ws_data")
        end

        private

        def seed_hr_solution_ws_data
          category = create_solution_category
          return if category.blank?
          seed_folder(category.id, 'HR policies')
        end

        def seed_it_solution_ws_data
          category = create_solution_category
          return if category.blank?
          seed_folder(category.id, 'IT policies')
        end

        def seed_facilities_solution_ws_data
          category = create_solution_category
          return if category.blank?
          seed_folder(category.id, 'Facilities policies')
        end

        def seed_legal_solution_ws_data
          category = create_solution_category
          return if category.blank?
          seed_folder(category.id, 'Legal policies')
        end

        def seed_finance_solution_ws_data
          category = create_solution_category
          return if category.blank?
          seed_folder(category.id, 'Finance policies')
        end

        def seed_all_purpose_solution_ws_data
          category = create_solution_category
          return if category.blank?
          seed_folder(category.id, 'Global policies')
        end

        def create_solution_category
          Solution::Category.seed(:account_id, :name, :workspace_id) do |category|
            category.account_id = current_account.id
            category.name = workspace_name
            category.workspace_id = workspace_id
          end
        end

        def seed_folder(category_id, category_name)
          Solution::Folder.seed_many(:account_id, :workspace_id, :category_id, :name, [[ category_name, :anyone]].map do |f|
            {
              account_id: current_account.id,
              category_id: category_id,
              name: f[0],
              visibility: ::Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[f[1]],
              workspace_id: workspace_id
            }
          end)
        end
      end
    end
  end
end

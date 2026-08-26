# frozen_string_literal: true

module Seeds
  module Account
    module Msp
      class Solutions < Seeds::BaseFixture
        include Seeds::Helper::SolutionConstants
        def seed
          begin
            @default_category = seed_categories([:account_id, :is_default, true], I18n.t('default_category', locale: account_language), I18n.t('default_category_description', full_domain: current_account.kbase_email, locale: account_language), true)
            @general_category = seed_categories([:account_id, :name, true], I18n.t('general_category', locale: account_language), I18n.t('general_description', locale: account_language), false)
            folders = seed_folders
            set_current_user
            seed_msp_articles(folders)
            folders.each do |folder_key, folder_id|
              workspace_id = (folder_key == :internal_policies) ? msp_client_workspace_display_id : global_workspace_display_id
              seed_accesses(folder_id, workspace_id)
            end
          rescue => e
            Rails.logger.error "MSP Account Fixtures failed in solution: #{e.message}"
            Rails.logger.error "Backtrace:\n#{e.backtrace.join("\n")}"
          end
        end

        private

        def seed_categories(seed_params, name, description, default = false)
          Solution::Category.seed(*seed_params) do |category|
            category.account_id = current_account.id
            category.name = name
            category.description = description
            category.is_default = default
            category.workspace_id = global_workspace_display_id
          end
        end

        def seed_folders
          folder_names = {
            default_folder: {name: I18n.t('default_folder', locale: account_language), category_id: @default_category.id},
            it_policies: {name: I18n.t('it_policies', locale: account_language), category_id: @general_category.id},
            internal_policies: {name: I18n.t('internal_policies', locale: account_language), category_id: @general_category.id}
          }

          folder_names.each_with_object({}) do |(key, folder_data), folder_hash|
            folder = Solution::Folder.seed(:category_id, :name) do |f|
              f.account_id = current_account.id
              f.category_id = folder_data[:category_id]
              f.name = folder_data[:name]
              f.visibility = (key == :internal_policies) ? ::Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:agents] : ::Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone]
              f.is_default = (key == :default_folder)
              f.workspace_id = global_workspace_display_id
              f.additional_data = { translations: ActiveSupport::HashWithIndifferentAccess.new }
            end
            folder_hash[key] = folder.id
          end
        end

        def seed_msp_articles(folders)
          it_policies_folder_id = folders[:it_policies]
          internal_policies_folder_id = folders[:internal_policies]

          seed_article('Password Management Policy (Sample)', it_policies_folder_id, global_workspace_display_id, PASSWORD_MANAGEMENT_POLICY_DESC, PASSWORD_MANAGEMENT_POLICY_DESC_UN_HTML)
          seed_article('Employee Code of Conduct (Sample)', internal_policies_folder_id, global_workspace_display_id, EMPLOYEE_CODE_OF_CONDUCT_DESC, EMPLOYEE_CODE_OF_CONDUCT_DESC_UN_HTML)
        end

        def seed_article(title, folder_id, workspace_id, desc, desc_html)
          Solution::Article.create(
            title: title,
            description: desc,
            folder_id: folder_id,
            user_id: current_user.id,
            status: ::Solution::Article::STATUS_KEYS_BY_TOKEN[:draft],
            account_id: current_account.id,
            desc_un_html: desc_html,
            workspace_id: workspace_id
          )
        end

        def msp_client_workspace_display_id
          ::Client::MSP_CLIENT_DISPLAY_ID
        end

        def global_workspace_display_id
          ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        end

        def seed_helpdesk_accesses(default_folder_id)
          current_account.accesses.create(
            accessible_type: 'Solution::FolderApplicability',
            accessible_id: default_folder_id,
            access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:workspaces]
          )
        end

        def seed_workspace_accesses(access_id, workspace_id)
          current_account.workspace_accesses.create(
            workspace_id: workspace_id,
            access_id: access_id
          )
        end

        def account_language
          @account_language ||= current_account.language
        end

        def set_current_user
          current_account.account_managers.first.make_current
        end

        def seed_accesses(folder_id, workspace_id)
          access = seed_helpdesk_accesses(folder_id)
          seed_workspace_accesses(access.id, workspace_id)
        end
      end
    end
  end
end

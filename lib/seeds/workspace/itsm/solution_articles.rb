# frozen_string_literal: true

module Seeds
  module Workspace
    module Itsm
      class SolutionArticles < Seeds::BaseFixture
        include Seeds::Helper::SolutionConstants

        def seed
          begin
            template_type = current_ws_template_type
            send("seed_#{template_type}_article_ws_data")
          rescue => e
            Rails.logger.info "Workspace Fixtures failed in solution articles #{e.message} and backtrace #{e.backtrace}"
          end
        end

        private

        def account
          current_account
        end

        def ws_solution_category
          account.solution_categories.find_by(name: workspace_name, workspace_id: workspace_id)
        end

        def seed_hr_article_ws_data
          fold_id = ws_solution_category&.folders&.find_by(name: 'HR policies')&.id

          Solution::Article.seed_many(:workspace_id, :title, :description, :folder_id, [
            { title: 'Employee Code of Conduct (Sample)',
              description: EMPLOYEE_CODE_OF_CONDUCT_DESC,
              folder_id: fold_id,
              user_id: current_user.id,
              status: ::Solution::Article::STATUS_KEYS_BY_TOKEN[:draft],
              account_id: account.id,
              desc_un_html: EMPLOYEE_CODE_OF_CONDUCT_DESC_UN_HTML,
              workspace_id: workspace_id
            }]
          )
        end

        def seed_it_article_ws_data
          fold_id = ws_solution_category&.folders&.find_by(name: 'IT policies')&.id
          Solution::Article.seed_many(:workspace_id, :title, :description, :folder_id, [
            { title: 'Password Management Policy (Sample)',
              description: PASSWORD_MANAGEMENT_POLICY_DESC,
              folder_id: fold_id,
              user_id: current_user.id,
              status: ::Solution::Article::STATUS_KEYS_BY_TOKEN[:draft],
              account_id: account.id,
              desc_un_html: PASSWORD_MANAGEMENT_POLICY_DESC_UN_HTML,
              workspace_id: workspace_id
            }]
          )
        end

        def seed_facilities_article_ws_data
          fold_id = ws_solution_category&.folders&.find_by(name: 'Facilities policies')&.id
          Solution::Article.seed_many(:workspace_id, :title, :description, :folder_id, [
            { title: 'Employee Office Travel Policy (Sample)',
              description: EMPLOYEE_OFFICE_TRAVEL_POLICY_DESC,
              folder_id: fold_id,
              user_id: current_user.id,
              status: ::Solution::Article::STATUS_KEYS_BY_TOKEN[:draft],
              account_id: account.id,
              desc_un_html: EMPLOYEE_OFFICE_TRAVEL_POLICY_DESC_UN_HTML,
              workspace_id: workspace_id
            }]
          )
        end

        def seed_legal_article_ws_data
          fold_id = ws_solution_category&.folders&.find_by(name: 'Legal policies')&.id
          Solution::Article.seed_many(:workspace_id, :title, :description, :folder_id, [
            { title: 'Legal Policy on Giving/Receiving gifts (Sample)',
              description: LEGAL_POLICY_ON_GIVING_RECEIVING_GIFTS_DESC,
              folder_id: fold_id,
              user_id: current_user.id,
              status: ::Solution::Article::STATUS_KEYS_BY_TOKEN[:draft],
              account_id: account.id,
              desc_un_html: LEGAL_POLICY_ON_GIVING_RECEIVING_GIFTS_DESC_UN_HTML,
              workspace_id: workspace_id
            }]
          )
        end

        def seed_finance_article_ws_data
          fold_id = ws_solution_category&.folders&.find_by(name: 'Finance policies')&.id
          Solution::Article.seed_many(:workspace_id, :title, :description, :folder_id, [
            { title: 'Expense Reimbursement Policy (Sample)',
              description: EXPENSE_REIMBURSEMENT_POLICY_DESC,
              folder_id: fold_id,
              user_id: current_user.id,
              status: ::Solution::Article::STATUS_KEYS_BY_TOKEN[:draft],
              account_id: account.id,
              desc_un_html: EXPENSE_REIMBURSEMENT_POLICY_DESC_UN_HTML,
              workspace_id: workspace_id
            }]
          )
        end

        def seed_all_purpose_article_ws_data
          fold_id = ws_solution_category&.folders&.find_by(name: 'Global policies')&.id
          Solution::Article.seed_many(:workspace_id, :title, :description, :folder_id, [
            { title: 'Employee Office Travel Policy (Sample)',
              description: EMPLOYEE_OFFICE_TRAVEL_POLICY_DESC,
              folder_id: fold_id,
              user_id: current_user.id,
              status: ::Solution::Article::STATUS_KEYS_BY_TOKEN[:draft],
              account_id: account.id,
              desc_un_html: EMPLOYEE_OFFICE_TRAVEL_POLICY_DESC_UN_HTML,
              workspace_id: workspace_id
            }]
          )
        end
      end
    end
  end
end

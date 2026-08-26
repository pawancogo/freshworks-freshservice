# frozen_string_literal: true

module StatusPage
  module Migrations
    class AccountDataExportService < BaseService
      private

      def migrate
        data = {
          organisation: organisation_data,
          account: account_data,
          workspace: workspace_data,
        }.tap do |hash|
          hash[:email_config] = email_config_params
        end
        writer.call(module_name: :account_data, data: data)
      end

      def organisation_data
        {
          domain: current_account.organisation_domain,
          freshid_org_uid: current_account.organisation_from_cache.org_uid
        }
      end

      def account_data
        {
          freshid_account_id: current_account.freshid_account_id,
          product_account_id: current_account.id,
          product_subdomain: current_account.full_domain,
          state: StatusPage::Constants::ACCOUNT_STATUS[current_account.subscription.state.to_sym],
          flags: current_account.flags.slice(*StatusPage.temp_flags)
        }.tap do |hash|
          hash[:id] = StatusPage.account_config.config[:account_id] if StatusPage.account_config
        end
      end

      def workspace_data
        {
          id: Workspace.current.display_id,
          state: Workspace.current.state
        }
      end

      def email_config_params
        primary_email_config = Workspace.current.primary_email_config
        EmailConfigBlueprint.render_as_hash(primary_email_config, view: :compact)
      end

      def ensure_migrate_cleanup; end
    end
  end
end

# frozen_string_literal: true
module Seeds
  module Account
    module Msp
      class Clients < Seeds::BaseFixture
        def seed
          seed_default_clients
        end

        private

        def seed_default_clients
          begin
            Rails.logger.info "seed_default_clients MSP"
            # We create default client here. Default Client will be mapped to default portal while seeding the portal.
            current_account.clients.create!({ name: I18n.t('itil.workspace.seed_data.default_client.name'),
                                              description: I18n.t('itil.workspace.seed_data.default_client.description'), primary: true,
                                              state: ::Workspace::WORKSPACE_STATE[:active], template_type: ::Workspace::TEMPLATE_TYPE[:it],
                                              seed_data: false, seed_template_data: false, workspace_strategy_attributes: strategy_attributes }) unless current_account.clients.exists?(display_id: ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

            msp_client = current_account.clients.create!({ name: current_account.name, description: I18n.t('itil.workspace.seed_data.msp_client.description'), primary: false,
                                              state: ::Workspace::WORKSPACE_STATE[:active], template_type: ::Workspace::TEMPLATE_TYPE[:it],
                                              seed_data: false, seed_template_data: false, workspace_strategy_attributes: strategy_attributes(true) }) unless current_account.clients.exists?(display_id: Client::MSP_CLIENT_DISPLAY_ID)
            unless current_account.aloha_signup?
              Rails.logger.info "seed_default_clients MSP Aloha flow"
              current_account.main_portal_from_cache.sync_main_portal_to_fid
              current_account.main_portal_from_cache.add_msp_client_mapping
              org_admin = (User.current&.email == current_account.admin_email) ? User.current : current_account.users.find_by(email: current_account.admin_email)
              org_admin.workspace_users.create!(workspace_id: msp_client.display_id)
              org_admin.map_workspace_to_freshid(msp_client.id) unless current_account.er_rbac_platform_integration?
            end
          rescue => e
            error_msg = "Seeding default clients failed for account: #{current_account.id} - message: #{e.message} with exception: #{e.backtrace&.join('\n')}"
            Rails.logger.error(error_msg)
          end
        end

        def strategy_attributes(msp_client = false)
          # First created user is the signed up user and hence we set them as primary contact
          user = current_account.users.order(created_at: :asc).first
          first_name = user.first_name.to_s
          # last name is not mandatory in user table and dev seed data has it set to nil
          last_name = user.last_name || user.first_name
          email = user.email.to_s
          location_key = msp_client ? 'itil.workspace.seed_data.msp_client.location_name' : 'itil.workspace.seed_data.location_name'
          location = I18n.t(location_key)
          { strategy_type: ::WorkspaceStrategy.strategy_types[:client],
            meta_data: { primary_contact: { first_name: first_name, last_name: last_name, email: email } },
            location_attributes: { name: location } }
        end
      end
    end
  end
end

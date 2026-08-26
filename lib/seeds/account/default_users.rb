# frozen_string_literal: true
module Seeds
  module Account
    class DefaultUsers < Seeds::BaseFixture
      def seed
        contact_form = current_account.contact_form
        users = current_account.all_users
        users.includes(:flexifield).each do |user|
          begin
            # Contact form id is nil for system yser and admin user hence assigning contact form id to user
            user.flexifield.contact_form_id = contact_form&.id
            user.flexifield.save!
          rescue => e
            Rails.logger.error "Error while updating contact form id for user #{user.id} - #{e.message}"
          end
        end

        create_params = {
          name: "Rachel",
          email: "rachel@freshservice.com",
          deleted: true,
          helpdesk_agent: true,
          user_roles_attributes: [
            { role_id: current_account.roles.agent_role.id, scope: 0, group_id: nil }
          ]
        }
        create_params[:skip_freshid] = true if current_account.aloha_signup?
        UserCreateService.new({ user_params: create_params }).call
        jack_create_params = { email: "jack@freshservice.com", name: "Jack", job_title: "Manager"}
        jack_create_params[:skip_freshid] = true if current_account.aloha_signup?
        UserCreateService.new({ user_params: jack_create_params }).call
      end
    end
  end
end

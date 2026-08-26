# frozen_string_literal: true
module Users
  module Services
    class PublicInterface
      def contact_fields_for_privileged_user
        Users::Acl::PublicInterface.privilege?(privilege: :manage_restricted_field_group_placeholders) ? all_contact_fields : contact_fields
      end

      def all_contact_fields(current_account: Account.current)
        current_account.contact_form.all_contact_fields
      end

      def all_contact_fields_as_hash(current_account: Account.current)
        all_contact_fields(current_account: current_account).as_json.map { |item| item['contact_field'].symbolize_keys! }
      end

      def contact_fields(current_account: Account.current)
        current_account.contact_form.contact_fields
      end

      def contact_fields_from_cache(account: Account.current)
        account.contact_form.contact_fields_from_cache
      end

      def restricted_user_fields
        all_contact_fields - contact_fields
      end

      def agents_name_by_id(user_ids = [])
        load_agents(user_ids: user_ids).pluck(:user_id, :name).to_h
      end

      def users_name_by_id(user_ids = [])
        load_users(user_ids: user_ids).pluck(:id, :name).to_h
      end

      def user_details_for_business_rules(current_user: User.current)
        current_user ? current_user.as_blueprint(view: :support_business_rules) : {}
      end

      def custom_field_data(current_user: User.current)
        flexifield = current_user&.flexifield
        return nil unless flexifield

        flexifield_json = flexifield.as_json
        return nil unless flexifield_json&.key?('contact_field_data')

        flexifield_json['contact_field_data']&.symbolize_keys!
      end

      def unaccessible_workspace_ids(current_user: User.current)
        current_user.unaccessible_workspace_ids_to_user
      end

      private

      def load_agents(user_ids:, current_account: Account.current)
        agents = current_account.agents
        agents = current_account.agents.where(user_id: user_ids) if user_ids.present?
        agents
      end

      def load_users(user_ids:, current_account: Account.current)
        users = current_account.users
        users = current_account.users.where(id: user_ids) if user_ids.present?
        users
      end
    end
  end
end

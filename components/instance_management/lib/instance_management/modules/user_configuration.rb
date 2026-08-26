# frozen_string_literal: true

module InstanceManagement
  module Modules
    class UserConfiguration < InstanceManagement::Core::Configuration
      def scoper # Conditional copy of referred requesters
        User.contacts.unblocked.where(deleted: false, id: Account.current.copyable_user_list).includes(%i[user_emails departments tags flexifield secondary_user_emails location])
      end

      def find_configs_by_api_names(api_names)
        Account.current.all_users.where(deleted: false, api_name: api_names).includes(%i[user_emails departments tags flexifield secondary_user_emails location]).index_by(&:api_name)
      end

      def find_config_by_api_name(api_name, workspace = Workspace.current)
        Account.current.users.find_by(api_name: api_name)
      end

      def export(model)
        UserBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(user, api_name, model_hash, import_options = {})
        user ||= fetch_existing_user(api_name)
        resolve_custom_fields(model_hash)
        secondary_email_params(user, model_hash)
        model_hash[:location_id] = resolve(:LocationConfiguration, model_hash.delete(:location))
        model_hash[:reporting_manager_id] = resolve(:UserConfiguration, model_hash.delete(:reporting_manager), save_partially_completed: true)
        model_hash[:parent_id] = resolve(:UserConfiguration, model_hash.delete(:parent_id), save_partially_completed: true)
        department_users_params(model_hash)
        model_hash[:through_im_sandbox] = true
        model_hash[:parent_id] = model_hash.delete(:parent_id)
        model_hash[:api_token] = model_hash.delete(:single_access_token)
        model_hash[:populate_config] = true if user.new_record?
        self.class.preprocess_tags(model_hash[:tag_names] || '')
        user = create_or_update_user(user, api_name, model_hash)
        import_result(:completed, user)
      end

      def self.preprocess_tags(tags)
        tags = tags.split(',').map! { |t| t.strip }
        nt = tags - Account.current.tags_from_cache
        ntr = nt.map { |t| Helpdesk::Tag.new(name: t, tag_uses_count: 0, account_id: Account.current.id) }
        if ntr.present?
          Helpdesk::Tag.import!(ntr, on_duplicate_key_ignore: true)
          Account.current.clear_tags_from_cache
        end
        nil
      rescue => e
        ::Utils::TaggedLogger.info("message = #{e.message}", 'Exception', 'UserConfigTagsHandling', nrel: 1)
        ::Utils::TaggedLogger.info("backtrace = #{e.backtrace}", 'Exception', 'UserConfigTagsHandling')
        Account.current.clear_tags_from_cache
        nil
      end

      private

=begin
During Retry logic already imported requester is not
coming inside scoper. Hence added here
=end
      def fetch_existing_user(api_name)
        Account.current.users.find_by(api_name: api_name) || User.new(api_name: api_name)
      end

      def resolve_custom_fields(model_hash)
        contact_form = Account.current.contact_form
        custom_field_names = contact_form.contact_fields_from_cache.map { |f| f.name.to_sym }
        return model_hash if model_hash[:custom_field].blank?
        model_hash[:custom_field].slice!(*custom_field_names)
        ParamsHelper.assign_checkbox_value(model_hash[:custom_field], contact_form.all_custom_checkbox_fields.map(&:name)) if model_hash[:custom_field]
      end

      def secondary_email_params(user, user_params)
        user_email_hash = (user && !user.new_record?) ? user.user_emails.map { |u| [u.email, u.id] }.to_h : {}
        secondary_emails = (user_params.delete(:secondary_emails)&.split(',') || []).map(&:strip)
        all_emails = [user_params[:email]] | secondary_emails
        email_attributes = all_emails.map do |email|
          { id: user_email_hash[email], email: email, primary_role: email.eql?(user_params[:email]) }
        end
        user_email_hash.each do |email, id|
          next if all_emails.include?(email)
          email_attributes << { id: id, email: email, primary_role: false, _destroy: true }
        end
        user_params[:user_emails_attributes] = Hash[(0...email_attributes.size).zip email_attributes]
      end

      def department_users_params(model_hash)
        model_hash[:department_users_attributes] = {}
        department_ids = model_hash.delete(:departments) || []
        department_ids.map! { |api_name| resolve(:DepartmentConfiguration, api_name, save_partially_completed: true) }.compact
        model_hash[:department_users_attributes][:department_id] = department_ids.join(',')
      end

      def construct_hyperlink(model)
        "/itil/requesters/#{model.id}"
      end

      def fallback_url(_workspace_id)
        '/itil/requesters'
      end

      def create_or_update_user(user, api_name, model_hash)
        if user.new_record?
          UserCreateService.new({ user_params: model_hash.merge(skip_user_activation_email: true, api_name: api_name) }).call
        else
          UserUpdateService.new({ user_params: model_hash, user_id: user.id }).call
        end
      end
    end
  end
end

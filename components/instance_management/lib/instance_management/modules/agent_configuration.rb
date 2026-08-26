# frozen_string_literal: true

module InstanceManagement
  module Modules
    class AgentConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Agent.where(users: { deleted: false }).includes([user: %i[user_emails departments tags flexifield secondary_user_emails location]])
      end

      def find_config_by_api_name(api_name, workspace = Workspace.current)
        Account.current.agents.find_by(api_name: api_name)
      end

      def export(model)
        AgentBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(agent, api_name, model_hash, import_options = {})
        agent ||= scoper.new(api_name: api_name)
        user = User.find_by(api_name: api_name)
        agent.user_id ||= user.id if user.present?
        user_params = model_hash[:user].presence || {}
        agent_params = model_hash.except(:user)
        resolve_custom_fields(user_params)
        secondary_email_params(agent.user, user_params)
        user_params[:work_schedule_id] = resolve(:WorkScheduleConfiguration, user_params.delete(:work_schedule), save_partially_completed: true)
        user_params[:location_id] = resolve(:LocationConfiguration, user_params.delete(:location), save_partially_completed: true)
        user_params[:reporting_manager_id] = resolve(:UserConfiguration, user_params.delete(:reporting_manager), save_partially_completed: true)
        department_users_params(user_params)
        load_config_params(user_params) if Account.current.route_iq_enabled?
        UserConfiguration.preprocess_tags(user_params[:tag_names] || '')
        agent_params = agent_params.except!(:occasional) if import_options[:pass].present? && import_options[:pass] >= 1
        agent.save_agent!(user_params.merge(skip_user_activation_email: true, api_name: api_name), agent_params.merge(skip_agent_create_admin_email: true))
        import_result(:completed, agent)
      end

      def sync_configuration_cache(entity_api_name, model_id, model)
        super
        Workspace.current.cache_configuration(:UserConfiguration, entity_api_name, model.user_id)
      end

      private

      def resolve_custom_fields(model_hash)
        contact_form = Account.current.contact_form
        custom_field_names = contact_form.contact_fields_from_cache.map { |f| f.name.to_sym }
        return model_hash if model_hash[:custom_field].blank?
        model_hash[:custom_field].slice!(*custom_field_names)
        ParamsHelper.assign_checkbox_value(model_hash[:custom_field], contact_form.all_custom_checkbox_fields.map(&:name)) if model_hash[:custom_field]
      end

      # TODO: move to the model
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

      def load_config_params(model_hash)
        workload_configs = model_hash.delete(:workload_configs) || []
        model_hash[:workload_configs_attributes] = workload_configs
      end

      def construct_hyperlink(model)
        "/agents/#{model.id}"
      end

      def fallback_url(_workspace_id)
        '/agents'
      end
    end
  end
end

# frozen_string_literal: true

module SeedFixtures
  class HrDataManagementConfig
    attr_accessor :account, :usr_fg_labels

    def initialize(account)
      @account = account
      @usr_fg_labels = ['Basic Information', 'Additional Information']
    end

    def seed_data(seed_priv = false)
      begin
        account = Account.current
        default_groups = seed_user_field_groups(account)
        map_user_fields_to_field_groups(default_groups, account)
        seed_doc_gen_privileges(account) if seed_priv
        true
      rescue => e
        Rails.logger.info "Error while seeding fixtures for HrDataManagementConfig : #{e.message} : #{e.backtrace}"
        raise e
      end
    end

    private

    def fetch_usr_field_group_attr(account)
      account_admin = account.admin_task_agents.first
      @usr_fg_labels.map do |label|
        {
          account_id: account.id,
          label: label,
          name: "fg_#{label.strip.gsub(/\s/, '_').downcase}".squeeze('_'),
          visibility: UserFieldGroup.visibilities[:all_admins],
          form_id: account.contact_form.id,
          default: true,
          api_name: UserFieldGroup.api_name_formator(label),
          created_by: account_admin&.id,
          updated_by: account_admin&.id,
          created_at: Time.current,
          updated_at: Time.current
        }
      end
    end

    def seed_user_field_groups(account)
      usr_field_group_attr = fetch_usr_field_group_attr(account)
      usr_field_group_attr.each do |attr|
        user_field_group = UserFieldGroup.find_or_initialize_by(name: attr[:name], account_id: attr[:account_id])
        user_field_group.skip_contact_fields_clear_cache = true
        user_field_group.update!(attr)
      end
      account.user_field_groups
    end

    def map_user_fields_to_field_groups(default_groups, account)
      basic_information_group = default_groups.find { |group| group.label == @usr_fg_labels[0] }
      additional_information_group = default_groups.find { |group| group.label == @usr_fg_labels[1] }

      basic_information_fields = %w[first_name last_name job_title phone mobile time_zone language]
      account.all_contact_fields.where(name: basic_information_fields).each do |contact_field|
        contact_field.skip_clear_cache = true
        contact_field.update!(user_field_group_id: basic_information_group.id)
      end
      account.all_contact_fields.where.not(name: basic_information_fields).each do |contact_field|
        contact_field.skip_clear_cache = true
        contact_field.update!(user_field_group_id: additional_information_group.id)
      end
      account.contact_form.clear_contact_fields_cache
      account.all_contact_fields.each { |contact_field| contact_field.clear_memoized_cache }
    end

    def seed_doc_gen_privileges(account)
      privileges = Helpdesk::Roles.const_get('GENERATE_DOC_GEN_PRIVILEGE')
      account.roles.each do |role|
        abilities = role.abilities
        report_abilities = role.report_abilities
        next unless abilities.include?(:manage_tickets)
        role_params = {privilege_list: (abilities | report_abilities | privileges)}
        RoleUpdateService.new({role_params: role_params, role_obj: role}).call
      end
    end
  end
end

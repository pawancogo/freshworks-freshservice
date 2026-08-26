# frozen_string_literal: true
module Import
  module Customers
    class ClientContact < Import::Customers::Requester
      def initialize(parameters = {})
        super(parameters)
        @field_label[:workspace_id] = I18n.t('itil.requester_import.workspace_id')
        @default_field_names.push('workspace_id')
      end

      def default_validations
        item_params = @params_hash[:"#{@type}"]
        load_item(item_params)
        validate_workspace(item_params)
        return if @failed_items.present?

        @locations = fetch_values('cmdb_locations') if item_params[:location_id].present?
        @departments = fetch_values('departments') if item_params[:department].present?
        validate_secondary_emails(item_params) if item_params[:secondary_emails].present?
        validate_emails(item_params)
        process_active_flag(item_params)

        validate_last_name(item_params)
        # Just sanitize the boolean fields. These will be validated in ContactDelegator.
        sanitize_ticket_workspace_head(item_params)
        sanitize_department(item_params)
        sanitize_location(item_params)
        sanitize_department_head(item_params)

        validate_ad_user_attributes(item_params)
        validate_language_and_time(item_params)
        validate_privileges(item_params)
        validate_freshid_v2_attributes(item_params)
        validate_user_ext(item_params)
        validate_required_fields(item_params)
        validate_custom_fields(item_params)
        validate_reporting_manager(item_params)
        # Add ContactDelegator validation if basic validations pass
        validate_with_contact_delegator(item_params) if @failed_items.blank?
        item_params.extract!(:department, :secondary_emails, :belongs_to_workspace_ids, :reporting_manager)
      rescue => e
        Rails.logger.error("Error during default validations in Contact Import: #{e.message}, #{e.backtrace.join("\n")}")
        @failed_items = { multiple: I18n.t('itil.requester_import.errors.internal_error', error: e.message) }
      end

      def save_item(row, row_index)
        item_params = @params_hash[:"#{@type}"]
        # Delete params that are empty or nil. Otherwise, it will end up removing attributes which violates the requirement.
        item_params.delete_if { |_, value| value.nil? }

        process_item(item_params)
      rescue => e
        Rails.logger.error("Error during save_item in Contact Import: #{e.message}, #{e.backtrace.join("\n")}")
        @failed_items = { multiple: I18n.t('itil.requester_import.errors.internal_error', error: e.message) }
      ensure
        handle_failed_items(row_index, item_params)
      end

      def notify_via_email(corrupted = false)
        UserNotifier.notify_import(email_params(corrupted)).deliver_custom
      end

      private

      def process_item(item_params)
        if @item.nil?
          create_new_item
        else
          update_existing_item(item_params)
        end
      end

      def create_new_item
        @item = current_account.send("#{@type.pluralize}").new
        set_validatable_custom_fields
        create_contact
      end

      def update_existing_item(item_params)
        set_validatable_custom_fields
        handle_item_activation(item_params)
        set_secondary_emails_if_needed
        update_contact(item_params)
      end

      def handle_item_activation(item_params)
        return unless should_toggle_activation?(item_params)

        item_params[:deleted] ? @item.deactivate_contact! : @item.reactivate_contact!
      end

      def should_toggle_activation?(item_params)
        item_params.key?(:deleted) &&
          !@item.deleted.eql?(item_params[:deleted]) &&
          !@item.agent?
      end

      def set_secondary_emails_if_needed
        return unless current_account.login_with_alias? && @sec_emails.blank?

        @sec_emails = @item.user_emails.where(primary_role: false).map(&:email)
      end

      def update_contact(user_params)
        update_service = UserUpdateService.new({ user_params: user_params, user_id: @item.id, sec_emails_param: @sec_emails, options: {validatable_custom_fields: @item.validatable_custom_fields.dig(:fields) }})
        @item = update_service.call
        @updated += 1 and return if @item.present? && @item.errors.blank?
        errors = update_service.user.errors
        update_errors(errors)
      end

      def create_contact
        @params_hash[:user][:helpdesk_agent] = false
        create_service = UserCreateService.new({ user_params: @params_hash[:user], options: { validatable_custom_fields: @item.validatable_custom_fields.dig(:fields) }})
        @item = create_service.call
        @created += 1 and return if @item.present? && @item.errors.blank?
        errors = create_service.user.errors
        update_errors(errors)
      end

      def update_errors(errors)
        if errors.any?
          errors.messages.each do |key, message|
            if key == :base
              @failed_items[:multiple] ||= ''
              @failed_items[:multiple] += "#{message}\n"
            else
              @failed_items[key] ||= message.join(', ')
            end
          end
        else
          @failed_items[:multiple] = I18n.t('itil.requester_import.errors.internal_error')
        end
      end

      def validate_workspace(item_params)
        workspace_id = item_params[:workspace_id]&.delete_prefix('CLI-').to_i
        if workspace_id.blank? || workspace_id <= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          set_failed_item(:workspace_id, 'itil.requester_import.errors.invalid_workspace')
          return false
        end

        workspace = Workspace.find_by(display_id: workspace_id)
        current_workspaces = @item&.belongs_to_workspace_ids
        if workspace.blank? || !workspace.active? || (current_workspaces.present? && !current_workspaces.include?(workspace_id))
          set_failed_item(:workspace_id, 'itil.requester_import.errors.invalid_workspace')
          return false
        end

        workspace.make_current
        item_params[:belongs_to_workspace_ids] = [workspace_id]
        item_params[:workspace_users_attributes] = { workspace_id: workspace_id.to_s }
        item_params.delete(:workspace_id)
      end

      def validate_last_name(item_param)
        if item_param[:last_name].blank? || item_param[:last_name].strip.empty?
          set_failed_item(:last_name, "imports.csv_errors.required_field")
        elsif item_param[:last_name].to_s.length > User::FRESHID_V2_FIELD_MAX_LENGTH
          set_failed_item(:last_name, "user.errors.too_long_too_short", { current_count: item_param[:last_name].to_s.length, element_type: 'characters', min_count: 1, max_count: ClientValidation::MAX_STR_LENGTH })
        end
      end

      def validate_emails(item_params)
        if item_params[:email].blank?
          set_failed_item(:email, 'itil.requester_import.errors.primary_email_missing')
        elsif item_params[:email].to_s.length > User::FRESHID_V2_FIELD_MAX_LENGTH
          set_failed_item(:email, 'user.errors.too_long_too_short', { current_count: item_params[:email].to_s.length, element_type: 'characters', min_count: 3, max_count: User::FRESHID_V2_FIELD_MAX_LENGTH })
        elsif !item_params[:email].to_s.match(AccountConstants::EMAIL_VALIDATOR)
          set_failed_item(:email, 'flash.general.invalid_email')
        end
        sanitize_secondary_emails(item_params) if @failed_items.blank?
      end

      def sanitize_secondary_emails(item_params)
        all_emails = item_params[:secondary_emails].to_s.split(',').map(&:strip)
        all_emails = @item&.secondary_emails.try(:split, ",") if all_emails.empty?
        all_emails = [] if all_emails.nil?
        all_emails.map!(&:downcase).uniq!
        item_params[:secondary_emails] = current_account.user_emails.where(email: all_emails)
      end

      def sanitize_ticket_workspace_head(item_params)
        return if item_params[:ticket_workspace_head].blank?
        key = :ticket_workspace_head
        item_params[key] = string_to_boolean(item_params[key])
      end

      def sanitize_department_head(item_params)
        return if item_params[:department_head].blank?
        key = :department_head
        item_params[key] = string_to_boolean(item_params[key])
      end

      def sanitize_department(item_params)
        return clear_department_attributes(item_params) if item_params[:department].blank?

        department_names = parse_department_names(item_params[:department])
        department_ids = resolve_department_ids(department_names)
        validate_department_resolution(department_names, department_ids)
        return if @failed_items.present?
        set_department_attributes(item_params, department_ids)
      end

      def clear_department_attributes(item_params)
        item_params.delete(:department_users_attributes)
      end

      def parse_department_names(department_string)
        department_string.split(',').map(&:strip).reject(&:blank?) || []
      end

      def resolve_department_ids(department_names)
        department_ids = []
        department_names.each do |dept|
          department_id = @departments[html_amp_sanitize(dept.strip.downcase)]
          department_ids << department_id if department_id.present?
        end
        department_ids
      end

      def validate_department_resolution(department_names, department_ids)
        if department_ids.size != department_names.size
          set_failed_item(:department, 'activerecord.errors.messages.department_not_available',
                          department_names: department_names.join(', '))
        elsif department_ids.size > Client::NUMBER_OF_DEPARTMENT_ALLOWED_FOR_USERS
          set_failed_item(:department, "flash.import.errors.department_limit_exceeded",
                          param: Client::NUMBER_OF_DEPARTMENT_ALLOWED_FOR_USERS)
        end
        true
      end

      def set_department_attributes(item_params, department_ids)
        if department_ids.present?
          item_params[:department_users_attributes] = { department_id: department_ids.join(',') }
        else
          item_params.delete(:department_users_attributes)
        end
      end

      def sanitize_location(item_params)
        if item_params[:location_id].present?
          location_id = @locations[html_amp_sanitize(item_params[:location_id].strip.downcase)]
          if location_id.present?
            item_params[:location_id] = location_id
          else
            set_failed_item(:location_id, 'cmdb.import.errors.invalid_location', { location_name: item_params[:location_id] })
          end
        else
          item_params.delete(:location_id)
        end
      end

      def validate_with_contact_delegator(item_params)
        # Prepare delegator parameters similar to api_contacts_controller
        delegator_params = build_delegator_params(item_params)

        # Create a temporary item instance if @item is nil (for new records)
        # This prevents the "undefined method 'new_record?'" error
        item_for_validation = @item || current_account.users.new

        # Create ContactDelegator instance
        contact_delegator = ContactDelegator.new(delegator_params, item_for_validation)

        # Validate using ContactDelegator
        return if contact_delegator.valid?
        # Extract and add ContactDelegator errors as failed items
        update_errors(contact_delegator.errors)
      end

      def build_delegator_params(item_params)
        # Build parameters for ContactDelegator similar to api_contacts_controller#delegator_validation
        {
          user_emails: @item&.try(:user_emails) || [],
          secondary_emails: item_params[:secondary_emails] || [],
          primary_email: item_params[:email],
          department_ids: item_params[:department_users_attributes]&.dig(:department_id)&.split(',')&.map(&:to_i),
          department_head: item_params[:department_head],
          reporting_manager_id: item_params[:reporting_manager_id],
          location_id: item_params[:location_id],
          belongs_to_workspace_ids: item_params[:belongs_to_workspace_ids],
          custom_fields: item_params[:custom_field],
          external_id: item_params[:external_id],
          skip_mandatory_fields_validation: false,
          is_update: @item.present?,
          ticket_workspace_head: item_params[:ticket_workspace_head]
        }
      end

      def email_params(corrupted = false)
        emailer_params = {
          user: @current_user,
          account: Account.current,
          type: @params[:type],
          total: @rows&.count,
          created_count: @created,
          updated_count: @updated,
          failed_count: @failure_array.count,
          imported_file_name: @customer_params[:file_name],
          client_list_view: Account.current.full_domain + 'a/clients/view/all',
          service_desk_url: WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('full_domain'),
          service_desk_name: WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('service_desk_name'),
        }
        if corrupted
          emailer_params[:corrupted] = true
        else
          if @failure_array.present?
            emailer_params[:file_path] = failed_file_path
            emailer_params[:file_name] = failed_file_name
          end
          emailer_params[:import_success] = true if @failure_array.empty?
        end
        emailer_params
      end

      def handle_failed_items(row_index, item_params)
        return if @failed_items.blank?

        @failed_items[:row_index] = row_index
        @failed_items[:contact_email] = item_params[:email]
        @failure_array.push(@failed_items)
      end
    end
  end
end

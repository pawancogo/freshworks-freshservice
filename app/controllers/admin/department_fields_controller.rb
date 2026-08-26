class Admin::DepartmentFieldsController < Admin::AdminController
    include GlobalOnlyModuleValidationConcern
    before_action :load_form
    before_action :parse_params, only: [:update]

    def index
      @fields_to_render = @form.active_fields
      @fields_to_render = WorkspaceStrategies::Helpers::DepartmentField.fetch(:filter_keys, @fields_to_render)
      respond_to do |format|
        format.html {
          @fields_json = fields_as_json @fields_to_render
        }
        format.json { render :json => @fields_to_render }
      end
    end

    def update
      fields_before_update = active_fields_json
      error_occured = true
      begin
        store_deleted_field_ids(JSON.parse(params['jsonData'])) if Account.current.sandbox_v3?
        if @form.update(@form_params)
          error_occured = false
          @fields_to_render = @form.active_fields
          @fields_json = fields_as_json @fields_to_render
          process_flash_message
          fields_after_update = active_fields_json
          Sandbox::MarkFormservFieldChanges.new(DepartmentFormField.name.underscore, @form, fields_before_update, fields_after_update, @deleted_field_ids).perform
        else
          flash_message = I18n.t('company_field.form_error')
          form_error = @form.errors.messages
          unless form_error[:fields].nil?
              error_messages = form_error[:fields].first.is_a?(String) ? JSON.parse(form_error[:fields].first) : [form_error[:fields].first]
              error_messages.each do |error_message|
                if error_message.to_s =~ /'name'.*already exists/ || error_message.to_s =~ /'label'.*already exists/
                  field_name = error_message[:developerMessage].split(/'/)[-2]
                  if field_name.in?(@form.default_fields.map(&:label))
                    error_field = @form.fields.detect { |field| field.id.blank? && field.label == field_name }
                    unless error_field.try(:placeholder).blank?
                      field_name = error_field.placeholder
                      error_field.label = error_field.placeholder
                      error_field.placeholder = nil
                    end
                    flash_message = I18n.t('company_field.default_field_update_error',:default_field_name => field_name)
                  else
                    error_field = @form.fields.detect { |field| field.name == field_name || field.label == field_name }
                    field_name = error_field.try(:label)
                    flash_message = I18n.t('company_field.name_already_exists',:field_name => field_name)
                  end
                elsif error_message.to_s.include?("Max custom fields reached".freeze)
                  field_key = error_message.keys.first
                  flash_message = I18n.t('company_field.maximum_field_reached', field_name: field_key.sub('cf_',''))
                end
              end 
          end
          process_flash_message flash_message
        end
        enqueue_reverse_sync
      rescue => e
        flash_message = I18n.t('company_field.form_error')
        process_flash_message flash_message
      ensure
        if (error_occured) 
          @fields_to_render = @form.fields.reject { |field| field.field_class.blank? && field.deleted? }  
        else
          @fields_to_render = @form.fields.reject { |field| field.deleted? }
        end
        @fields_to_render = WorkspaceStrategies::Helpers::DepartmentField.fetch(:filter_keys, @fields_to_render)
        @fields_json = fields_as_json @fields_to_render
        render action: 'index'
      end
    end

    private

    def parse_params
      form_params = {fields: (JSON.parse params[:jsonData])}
      
      form_params[:fields] = form_params[:fields].delete_if { |field| field["id".freeze].nil? && field["action".freeze] == "delete".freeze }

      form_params[:fields].each_with_index do |field_param, i|
        field_param.symbolize_keys!
        field_param[:label] = RailsFullSanitizer.sanitize(field_param[:label])
        if field_param[:position].blank? || field_param[:position] != i+1
          field_param[:position] = i+1
          field_param[:action] ||= "update".freeze
        end

        generate_field_name(field_param) if field_param[:id].nil? || field_param[:name] == 'cf_'.freeze

        # Hack to avoid changing default field labels.
        if !field_param.fetch(:custom, true)
          translation_key = "itil.departments.#{field_param[:name]}"
          field_param[:placeholder] = I18n.t(translation_key, locale: :en)
          field_param[:label] = I18n.t(translation_key, locale: :en)
          if field_param[:field_type].include?("default_")
            field_param[:field_type].gsub!('default_', '')
          end
          field_param[:action] == 'update'.freeze if field_param[:action] == 'delete'.freeze
        end

        # Handling the deleted fields.
        if field_param[:action] == "delete".freeze
          field_param[:deleted] = true
          field_param[:field_class] = "delete-#{field_param[:id]}"
        end
        # Handle date fields.
        field_param[:field_type] = "custom_date_time".freeze if field_param[:field_type] == "custom_date".freeze
        field_param[:type] = DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[field_param[:field_type].to_sym]
      end
      @form_params = form_params
    end

    def generate_field_name(field_param)
      field_param[:name] = field_param[:label].gsub('-', '_').parameterize('_').blank? ? "cf_#{(Time.now.to_f * 1000000).to_i.to_s}" : "cf_#{field_param[:label].strip.gsub('-', '_').parameterize('_').downcase}"
    end

    def fields_as_json(fields)
      fields.map do |field|
        self_json = field.as_json
        self_json[:field_type] = field.field_type
        self_json[:dom_type] = field.dom_type
        self_json[:admin_choices] = field.admin_choices
        self_json[:required_for_agent] = field.required
        self_json[:action] = field.action
        if field.default?
          translation_key = "itil.departments.#{field.name}"
          self_json[:label] = Itil::Department::NON_MSP_DEFAULT_FIELDS.include?(field.name) ? I18n.t(translation_key) : msp_content_change(translation_key)
        end
        self_json.delete("choices".freeze)
        self_json
      end.to_json
    end
    
    def process_flash_message(message=nil)
      if message.nil?
        type = msp_enabled? ? I18n.t('department.department_field_msp') : I18n.t('department.department_field')
        flash[:notice] = I18n.t('company_field.success_message', :type => type)
      else
        flash[:error] = message
      end
    end

    def load_form
      @form = current_account.department_form_from_cache
    end

    def enqueue_reverse_sync
      return unless valid_reverse_sync?
      args = {
        sandbox_account_id: Account.current.sandbox_account_id,
        synchronizer_name: 'DepartmentFormSynchronizer',
        field_data: active_fields_json,
        deleted_record_ids: @deleted_field_ids,
        user_id: User.current.id
      }
      SidekiqWorker.enqueue(Sandbox::ReverseSyncWorker, args)
    end

    def store_deleted_field_ids(fields)
      @deleted_field_ids = fields.select { |field| field['action'].eql?('delete') }
      @deleted_field_ids = @deleted_field_ids.map { |field| field['id'] }
    end

    def valid_reverse_sync?
      Workspace.multi_workspace_mode? && Workspace.current.global_workspace? && Account.current.has_sandbox?
    end

    def active_fields_json
      active_fields = @form.active_fields
      active_fields = WorkspaceStrategies::Helpers::DepartmentField.fetch(:filter_keys, active_fields)
      JSON.parse(active_fields.to_json)
    end
end

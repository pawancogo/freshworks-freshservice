# frozen_string_literal: true
# rubocop:disable all
# :nocov:

# Referrence: https://supremeone.runwayci.com/freshservice/code_console/342024

class MigrationService::Steps::OrganizeWs::ApiNamePopulator < ::MigrationService::Steps::Base
  MODULES = [
    'Workspace',
    'User',
    'Agent',
    'WorkspacePrivilege',
    'Role',
    'ContactField',
    'ContactFieldChoice',
    'Itil::RequesterGroup',
    'Itil::Vendor',
    'Itil::Product',
    'Cmdb::CiType',
    'Cmdb::CiTypeField',
    'Cmdb::NestedField',
    'Cmdb::CiTypeFieldValues',
    'Cmdb::Finance::Depreciation',
    'Cmdb::Location',
    'Cmdb::RelationshipType',
    'Cmdb::ConfigItem',
    'BusinessCalendar',
    'BusinessCalendarPolicy',
    'Catalog::Category',
    'Catalog::Item',
    'DocumentTemplate',
    'Group',
    'Helpdesk::TicketField',
    'Helpdesk::NestedTicketField',
    'Helpdesk::Section',
    'Helpdesk::TicketStatus',
    'Helpdesk::TicketSource',
    'Itil::CustomFormField',
    'Itil::SharedPicklistValue',
    'Itil::NestedField',
    'Itil::Status',
    'Helpdesk::SlaPolicy',
    'Helpdesk::OlaPolicy',
    'Itil::Cab',
    'Itil::Department',
    'StateMachine::StateFlow',
    'BusinessRule',
    'Workflow::WfBase',
    'Itil::BusinessObject',
    'Itil::Credentials',
    'Helpdesk::PicklistValue',
    'Itil::PicklistValue',
    'WorkSchedule'
  ]

  def perform
    begin
      ::Utils::TaggedLogger.info("message = account started", 'PopulateApiName')
      self.class::MODULES.each do |model|
        ::Utils::TaggedLogger.info("model = #{model} | message = started", 'PopulateApiName')
        # incase of contact field the default should be run first and followed by custom fields
        records = model.eql?('ContactField') ? ActiveRecord::Base.const_get(model).where(account_id: Account.current.id).order(:field_type) : ActiveRecord::Base.const_get(model).where(account_id: Account.current.id)
        if model.eql?("BusinessCalendar")
          records.each do |record|
            record.workspace&.make_current
            record.update(api_name: nil)
          end
        else
          records.update_all_in_batches({ api_name: nil })
        end

        if model.in?(['Itil::SharedPicklistValue', 'Helpdesk::PicklistValue', 'Itil::PicklistValue'])
          ::Utils::TaggedLogger.info("model = #{model} | message = completed", 'PopulateApiName')
          next
        end

        records.find_in_batches(batch_size: 100) do |batch|
          batch.each do |record|
            begin
              if record.respond_to?(:workspace)
                record.workspace&.make_current || Workspace.primary_workspace.make_current
              else
                Workspace.reset_current
              end
              if record.is_a?(Catalog::Item)
                if record.category.blank?
                  ::Utils::TaggedLogger.info("catalog_item_id = #{record.id} | message = catalog category not found", 'PopulateApiName')
                  next
                end

              elsif record.is_a?(Itil::Department)
                dept_form = Account.current.department_forms.first
                if dept_form.blank?
                  ::Utils::TaggedLogger.info("department_id = #{record.id} | message = department form was not found", 'PopulateApiName')
                  next
                end
                if dept_form.service_form_id.blank?
                  ::Utils::TaggedLogger.info("department_id = #{record.id} | message = department form service_form_id was not found", 'PopulateApiName')
                  next
                end
              elsif (record.is_a?(Helpdesk::SlaPolicy) || record.is_a?(Helpdesk::OlaPolicy)) && record.deleted
                ::Utils::TaggedLogger.info("policy_id = #{record.id} | message = setting deleted #{record.class.name} api_name to null", 'PopulateApiName')
                record.update_columns(api_name: nil)
                next
              elsif record.is_a?(Itil::BusinessObject)
                record.safe_send(:set_api_name)
                record.update_columns(api_name: record.api_name) if record.api_name_changed?
                lego_entity = record.lego_entity

                # overriden to ignore unneccessary save/callbacks
                def lego_entity.update_business_object; end
                def lego_entity.populate_field_configurations; end
                def lego_entity.delete_field_configurations; end
                def lego_entity.populate_api_names; end

                lego_entity.fields.each do |field|
                  field.api_name = "#{record.api_name}#{Itil::BusinessObject::API_NAME_MODULE_SEPARATOR}#{Itil::BusinessObject.api_name_formator(field.name)}"
                  ::Utils::TaggedLogger.info("api_name = #{field.api_name} | field_name = #{field.name} | message = setting lego field api name", 'PopulateApiName')
                end
                lego_entity.save
                next

              elsif record.is_a?(Workspace)
                if record.display_id.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
                  record.update_columns(api_name: 'global')
                  next
                elsif record.archived? # incase of archived workspace we need to nullify the api name in script during population
                  ::Utils::TaggedLogger.info("workspace_id = #{record.display_id} | message = setting archived workspace api_name to null", 'PopulateApiName')
                  record.update_columns(api_name: nil)
                  next
                end

              elsif record.is_a?(User)
                if record.forgotten? # todo: confirm once again
                  ::Utils::TaggedLogger.info("user_id = #{record.id} | message = skipped forgotten user", 'PopulateApiName')
                  next
                end
              end

              record.safe_send(:set_api_name)
              record.update_columns(api_name: record.api_name)
            rescue => e
              ::Utils::TaggedLogger.info("[Exception] klass = #{record.class} | id = #{record.id} | message = #{e.message}", 'PopulateApiName', nrel: 1)
              ::Utils::TaggedLogger.info("[Exception] backtrace = #{e.backtrace}", 'PopulateApiName')
            end
          end
        end

        ::Utils::TaggedLogger.info("model = #{model} | message = completed", 'PopulateApiName')
      end

      [Helpdesk::TicketField, Itil::CustomFormField].each do |klass|
        ::Utils::TaggedLogger.info("message = picklist processing started", 'PopulateApiName')

        klass.where(account_id: Account.current.id).find_each(batch_size: 100) do |field|
          begin
            ::Utils::TaggedLogger.info("model = #{klass} | id = #{field.id} | message = field picklist processing started", 'PopulateApiName')

            # level 1
            field.picklist_values.find_each(batch_size: 100) do |level1_choice|
              level1_choice.api_name = nil
              level1_choice.safe_send(:set_api_name)
              ::Utils::TaggedLogger.info("api_name = #{level1_choice.api_name} | klass = #{level1_choice.class} | id = #{level1_choice.id} | message = setting api name", 'PopulateApiName')
              level1_choice.update_columns(api_name: level1_choice.api_name)

              # level 2
              level1_choice.sub_picklist_values.find_each(batch_size: 100) do |level2_choice|
                level2_choice.api_name = nil
                level2_choice.safe_send(:set_api_name)
                ::Utils::TaggedLogger.info("api_name = #{level2_choice.api_name} | klass = #{level2_choice.class} | id = #{level2_choice.id} | message = setting api name", 'PopulateApiName')
                level2_choice.update_columns(api_name: level2_choice.api_name)

                # level 3
                level2_choice.sub_picklist_values.find_each(batch_size: 100) do |level3_choice|
                  level3_choice.api_name = nil
                  level3_choice.safe_send(:set_api_name)
                  ::Utils::TaggedLogger.info("api_name = #{level3_choice.api_name} | klass = #{level3_choice.class} | id = #{level3_choice.id} | message = setting api name", 'PopulateApiName')
                  level3_choice.update_columns(api_name: level3_choice.api_name)
                end
              end
            end
          rescue => e
            ::Utils::TaggedLogger.info("[Exception] klass = #{field.class} | id = #{field.id} | message = #{e.message}", 'PopulateApiName', nrel: 1)
            ::Utils::TaggedLogger.info("[Exception] backtrace = #{e.backtrace}", 'PopulateApiName')
          end

          ::Utils::TaggedLogger.info("model = #{klass} | id = #{field.id} | message = field picklist processing completed", 'PopulateApiName')
        end

        ::Utils::TaggedLogger.info("model = #{klass} | message = picklist processing completed", 'PopulateApiName')
      end

      ::Utils::TaggedLogger.info("message = category picklist processing started", 'PopulateApiName')
      Account.current.category_picklist_values.find_each(batch_size: 100) do |level1_choice|
        begin
          # level 1
          level1_choice.api_name = nil
          level1_choice.safe_send(:set_api_name)
          ::Utils::TaggedLogger.info("api_name = #{level1_choice.api_name} | klass = #{level1_choice.class} | id = #{level1_choice.id} | message = setting api name", 'PopulateApiName')
          level1_choice.update_columns(api_name: level1_choice.api_name)

          # level 2
          level1_choice.sub_picklist_values.find_each(batch_size: 100) do |level2_choice|
            level2_choice.api_name = nil
            level2_choice.safe_send(:set_api_name)
            ::Utils::TaggedLogger.info("api_name = #{level2_choice.api_name} | klass = #{level2_choice.class} | id = #{level2_choice.id} | message = setting api name", 'PopulateApiName')
            level2_choice.update_columns(api_name: level2_choice.api_name)

            # level 3
            level2_choice.sub_picklist_values.find_each(batch_size: 100) do |level3_choice|
              level3_choice.api_name = nil
              level3_choice.safe_send(:set_api_name)
              ::Utils::TaggedLogger.info("api_name = #{level3_choice.api_name} | klass = #{level3_choice.class} | id = #{level3_choice.id} | message = setting api name", 'PopulateApiName')
              level3_choice.update_columns(api_name: level3_choice.api_name)
            end
          end
        rescue => e
          ::Utils::TaggedLogger.info("[Exception] klass = #{level1_choice.class} | id = #{level1_choice.id} | message = #{e.message}", 'PopulateApiName', nrel: 1)
          ::Utils::TaggedLogger.info("[Exception] backtrace = #{e.backtrace}", 'PopulateApiName')
        end
      end
      ::Utils::TaggedLogger.info("message = category picklist processing completed", 'PopulateApiName')

      Account.current.workspaces.active_workspaces.each do |workspace|
        workspace.make_current
        service_form_modules.each do |module_type|
          begin
            ::Utils::TaggedLogger.info("workspace_id = #{Workspace.current.display_id} module_type = #{module_type} | message = started service form", 'PopulateApiName')

            module_handler = InstanceManagement::Core::ModuleFactory.get_handler(module_type)
            scoper = module_handler.safe_send(:scoper)
            if module_type == 'CatalogItemConfiguration'
              populate_ca_api_name(scoper)
            elsif service_form_modules.include?(module_type)
              populate_service_form_api_name(module_handler.safe_send(:service_form))
            end

            ::Utils::TaggedLogger.info("module_type = #{module_type} | message = completed service form", 'PopulateApiName')
          rescue => e
            ::Utils::TaggedLogger.info("[Exception] module_type = #{module_type} | workspace_id = #{workspace.display_id} | message = #{e.message}", 'PopulateApiName', nrel: 1)
            ::Utils::TaggedLogger.info("[Exception] backtrace = #{e.backtrace}", 'PopulateApiName')
          end
        end
      end

      clear_cache
      ::Utils::TaggedLogger.info("message = account completed", 'PopulateApiName')
    rescue => e
      ::Utils::TaggedLogger.info("message = failed to perform repopulation, exception:: #{e.inspect}, backtrace:: #{e.backtrace}", 'PopulateApiName', nrel: 1)
    end
  end

  def clear_cache
    ::MigrationService::Steps::OrganizeWs::ClearCache.new(Account.current).perform
    DataVersion::Account.reset_field_versions(account_id: Account.current.id)
    Account.current.workspaces.each do |workspace|
      workspace.make_current
      ['TicketFieldConfiguration', 'ChangeFieldConfiguration', 'ProblemFieldConfiguration', 'ReleaseFieldConfiguration', 'ChangeAnalysisFieldConfiguration'].each do |module_type|
        module_handler = InstanceManagement::Core::ModuleFactory.get_handler(module_type)
        module_handler.post_import_changes   
      end
      Workspace.reset_current
    end
  end

  def service_form_modules
    %w(CatalogItemConfiguration DepartmentFieldConfiguration PurchaseOrderFieldConfiguration VendorFieldConfiguration SoftwareFieldConfiguration TicketTaskFieldConfiguration ChangeTaskFieldConfiguration ReleaseTaskFieldConfiguration ProblemTaskFieldConfiguration ServiceCatalogSharedFieldConfiguration)
  end

  def populate_ca_api_name(scoper)
    scoper.each do |record|
      ::Utils::TaggedLogger.info("workspace_id = #{Workspace.current.display_id} catalog_item_id = #{record.id} | message = started catalog item", 'PopulateApiName')

      if record.category.blank?
        ::Utils::TaggedLogger.info("catalog_item_id = #{record.id} | message = catalog category not found", 'PopulateApiName')
        next
      end

      nullify_api_names(record)

      record.api_name = record.api_name_generator.call(record)
      record.flat_fields.each do |field|
        field.safe_send(:set_im_api_name)
        ::Utils::TaggedLogger.info("api_name = #{field.field_options['im_api_name']} | field = #{field.name} | message = setting field api name", 'PopulateApiName')
        next if field.choices.blank?
        set_field_choices_api_name(field)
      end
      record.save

      ::Utils::TaggedLogger.info("catalog_item_id = #{record.id} | message = completed catalog item", 'PopulateApiName')
    end
  end

  def nullify_api_names(record)
    record.flat_fields.each do |field|
      field.field_options.delete('im_api_name')
      field.field_options.delete(:im_api_name)
      next if field.choices.blank?
      return unless field._parent_form.api_name.present? && field.root_field.blank? && %w(custom_dropdown custom_multi_select_dropdown nested_field).include?(field.field_type)

      nullify_choices_api_name(field)

      return unless field.has_section?

      field.sec_fields.each do |field|
        nullify_choices_api_name(field)
      end
    end
    record.save
  end

  def set_field_choices_api_name(field)
    return unless field._parent_form.api_name.present? && field.root_field.blank? && %w(custom_dropdown custom_multi_select_dropdown nested_field).include?(field.field_type)

    set_choices_api_name(field)

    return unless field.has_section?

    field.sec_fields.each do |field|
      set_choices_api_name(field)
    end
  end

  def set_choices_api_name(level1)
    return unless %w(custom_dropdown custom_multi_select_dropdown nested_field).include?(level1.field_type)
    level2 = (level1.fields || []).first
    level3 = level2 && (level2.fields || []).first
    @choice_api_names = level1.safe_send(:fetch_all_choice_api_name, level1)
    level1.choices.each do |choice|
      api_name = "#{level1.safe_send(:im_api_name)}#{::InstanceManagementConcerns::ApiNameGenerator::API_NAME_MODULE_SEPARATOR}#{trim_api_name(level1.class.api_name_formator(choice.value), length: 30)}"
      choice.api_name = generate_choice_api_name(api_name, 0)
      next if choice.dependent_ids.blank?
      level1.safe_send(:sub_picklist_values, level2, choice.dependent_choice_ids).each do |l2_choice|
        api_name = "#{choice.api_name}#{::InstanceManagementConcerns::ApiNameGenerator::API_NAME_MODULE_SEPARATOR}#{trim_api_name(level1.class.api_name_formator(l2_choice.value), length: 30)}"
        l2_choice.api_name = generate_choice_api_name(api_name, 0)
        next if l2_choice.dependent_ids.blank?
        level1.safe_send(:sub_picklist_values, level3, l2_choice.dependent_choice_ids).each do |l3_choice|
          api_name = "#{l2_choice.api_name}#{::InstanceManagementConcerns::ApiNameGenerator::API_NAME_MODULE_SEPARATOR}#{trim_api_name(level1.class.api_name_formator(l3_choice.value), length: 30)}"
          l3_choice.api_name = generate_choice_api_name(api_name, 0)
        end
      end
    end
    @choice_api_names = nil
  end


  def nullify_choices_api_name(level1)
    return unless %w(custom_dropdown custom_multi_select_dropdown nested_field).include?(level1.field_type)
    level2 = (level1.fields || []).first
    level3 = level2 && (level2.fields || []).first
    level1.choices.each do |choice|
      choice.api_name = nil
      next if choice.dependent_ids.blank?
      level1.safe_send(:sub_picklist_values, level2, choice.dependent_choice_ids).each do |l2_choice|
        l2_choice.api_name = nil
        next if l2_choice.dependent_ids.blank?
        level1.safe_send(:sub_picklist_values, level3, l2_choice.dependent_choice_ids).each do |l3_choice|
          l3_choice.api_name = nil
        end
      end
    end
  end

  def generate_choice_api_name(api_name, count)
    curr_api_name = (count > 0) ? "#{api_name}#{::InstanceManagementConcerns::ApiNameGenerator::API_NAME_INCREMENT_SEPARATOR}#{count}" : api_name
    unless curr_api_name.in?(@choice_api_names)
      @choice_api_names << curr_api_name
      return curr_api_name
    end
    count += 1
    generate_choice_api_name(api_name, count)
  end

  def set_serviceform_choices_api_name(field)
    return unless field.field_type.eql?(:custom_dropdown)
    @choice_api_names = (field.choices || []).collect(&:api_name)
    field.choices.each do |choice|
      api_name = [field.im_api_name, trim_api_name(field.class.api_name_formator(choice.value), length: 58)].compact.join(::InstanceManagementConcerns::ApiNameGenerator::API_NAME_MODULE_SEPARATOR)
      choice.api_name = generate_choice_api_name(api_name, 0)
    end
    @choice_api_names = nil
  end

  def populate_service_form_api_name(service_form)
    ::Utils::TaggedLogger.info("klass = #{service_form.class} | message = started service form item", 'PopulateApiName')

    nullify_service_form(service_form)

    service_form.flat_fields.each do |field|
      field.field_options['im_api_name'] = field.safe_send(:field_api_name)
      ::Utils::TaggedLogger.info("api_name = #{field.field_options['im_api_name']} | field = #{field.name} | message = setting field api name", 'PopulateApiName')
      next if field.choices.blank?
      set_serviceform_choices_api_name(field)
    end
    service_form.save

    ::Utils::TaggedLogger.info("klass = #{service_form.class} | message = completed service form item", 'PopulateApiName')
  end

  def nullify_service_form(service_form)
    service_form.flat_fields.each do |field|
      field.field_options['im_api_name'] = nil
      next if field.choices.blank?
      nullify_serviceform_choices_api_name(field)
    end
    service_form.save
  end

  def nullify_serviceform_choices_api_name(field)
    return unless field.field_type.eql?(:custom_dropdown)
    field.choices.each do |choice|
      choice.api_name = nil
    end
  end

  def trim_api_name(attribute, length: 230)
    attribute[0, length]
  end

  def self.update_migration_status(account, status)
    account.account_additional_settings.update_additional_settings({im_apiname_repopulation: status})
  end

  def self.get_migration_status(account)
    account.account_additional_settings.additional_settings[:im_apiname_repopulation]
  end

  def self.instance_creation_blocked?(account)
    status = get_migration_status(account)
    status.present? && status != 'completed'
  end

  def self.try_enqueue_api_name_populator(account, context, **options)
    can_repopulate_api_name = allow_api_name_repopulation(account, options, context)

    if can_repopulate_api_name
      migration_tools_absent = (account.ws_configs_migration? || account.ws_data_migration?).blank?
      update_migration_status(account, 'started')
      ::Utils::TaggedLogger.info('message = blocked instance creation', 'PopulateApiName', context)

      if options[:sync_population]
        InstanceManagement::PopulateApiNameWorker.new.perform({account_id: account.id, update_ic_and_csi: !migration_tools_absent})
        ::Utils::TaggedLogger.info("message = populate api_name worker completed", 'PopulateApiName', context)
      else
        jid = SidekiqWorker.enqueue(InstanceManagement::PopulateApiNameWorker, {account_id: account.id, update_ic_and_csi: !migration_tools_absent})
        ::Utils::TaggedLogger.info("message = populate api_name worker enqueued | jid = #{jid.inspect}", 'PopulateApiName', context)
      end
    end
  end

  def self.allow_api_name_repopulation(account, options, context='default')
    legacy_sandbox_config = ::Config.find_by(account_id: account.id, config_type: ::Config::TYPES[:sandbox_config])
    account_cloned_instance = account.cloned_instance&.reload
    account_is_production_instance = account_cloned_instance.present? && account_cloned_instance.production?
    other_active_instances_absent = account.cloned_instances.other_active_instances.blank?
    migration_not_in_progress = instance_creation_blocked?(account).blank?

    reqs = {
      legacy_sandbox_absent: legacy_sandbox_config.blank?,
      account_is_production_instance: account_is_production_instance,
      other_active_instances_absent: other_active_instances_absent,
      migration_not_in_progress: migration_not_in_progress,
      migration_attempted_first_time: get_migration_status(account) != 'completed',
      migration_allowed_in_env: Rails.env.production? || BaseRedis.get_key('ALLOW_API_NAME_RE_POPULATION').present?,
    }
    req_overrides = options[:requisites] || {}
    reqs.merge!(req_overrides)

    missing_reqs = reqs.select { |k, v| v.blank? }
    can_repopulate_api_name = missing_reqs.blank?

    unless can_repopulate_api_name
      ::Utils::TaggedLogger.info("message = api_name population skipped | missing_requisites = #{missing_reqs.inspect}", 'PopulateApiName', context)
    end

    can_repopulate_api_name
  end
end
# :nocov:
# rubocop:enable all

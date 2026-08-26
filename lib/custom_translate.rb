class CustomTranslate
  extend CustomTranslate::ModuleNames
  class << self
    def enable!
      Account.current.features.custom_translations.create
    end

    def disable!
      Account.current.features.custom_translations.destroy
    end

    def enabled?
      return Thread.current[:custom_labels] if Thread.current.key?(:custom_labels)
      Thread.current[:custom_labels] = Account.current&.features_included?(:custom_translations)
    end

    def translated_languages
      timestamp = BaseRedis.get_key(redis_key).to_i

      Account.current.itil_attachments.custom_translations.select(:description, :updated_at).map do |att|
        [att.description, att.updated_at.to_i > timestamp]
      end
    end

    # Applies translation based on strategy overrides.
    # Falls back to the default key if no override is found.
    def by_strategy(key, **options)
      return I18n.t("overrides.#{Account.current.mode}.#{key}", **options) if I18n.exists?("overrides.#{Account.current.mode}.#{key}")
      I18n.t(key, **options)
    end

    # Applies translation based on cloud strategy(itsm/esm/msp) overrides.
    # Falls back to the default key if no override is found.
    def by_cloud_strategy(key, **options)
      cloud_type = Account.current.cloud_type
      account_mode = Account.current.mode
      return I18n.t("overrides.#{account_mode}.#{cloud_type}.#{key}", **options) if
        I18n.exists?("overrides.#{account_mode}.#{cloud_type}.#{key}")

      I18n.t(key, **options)
    end

    def label(field_label)
      return field_label unless enabled?
      get_custom_field_translations(field_label) || field_label
    end

    # fields with &, >, <, non-breaking space are saved as &amp;, &gt;, &gt;, &nbsp;
    # custom translations are uploaded/cached as &, <, >, non-breaking space
    def unescaped_label(field_label)
      return field_label unless field_label
      return Nokogiri::HTML(field_label).text unless enabled?
      get_custom_field_translations(field_label) || Nokogiri::HTML(field_label).text
    end

    def get_translated_val(field_label)
      (field_label && enabled?) ? fetch_custom_field_translations(field_label) : field_label
    end

    def fetch_custom_field_translations(field_label)
      get_custom_field_translations(field_label) || field_label
    end

    def module_name(mod)
      return I18n.t("module_names.#{mod}") unless enabled? && Account.current.pirate_language?
      lang_hash = Account.current.custom_translations_from_cache(I18n.locale)
      lang_hash&.dig("module_names", mod.to_s) || I18n.t("module_names.#{mod}")
    end

    def module_name_or_self(mod)
      mod_name = mod.tr(" ", "_")
      return module_name(mod_name) if I18n.exists?("module_names.#{mod_name}")
      mod
    end

    def generate_yml
      labels = []
      Account.current.active_ticket_fields_from_cache.each do |ticket_field|
        next if ticket_field.default?
        labels << ticket_field.label
        labels << ticket_field.label_in_portal

        ticket_field.nested_ticket_fields.each do |nested_field|
          labels << nested_field.label
          labels << nested_field.label_in_portal
        end

        ticket_field.level1_choices.each do |picklist_value|
          labels << picklist_value.value
          picklist_value.sub_picklist_values.each do |sub_picklist_value|
            labels << sub_picklist_value.value
            sub_picklist_value.item_picklist_values.each do |item_value|
              labels << item_value.value
            end
          end
        end
      end

      Helpdesk::TicketStatus.status_objects_from_cache(Account.current).each do |status|
        labels << status.customer_display_name
        labels << status.name unless status.is_default?
      end

      if Account.current.features_included?(:default_category)
        Account.current.category_field_choices([:sub_picklist_values]).each do |picklist_value|
          labels << picklist_value.value
          picklist_value.sub_picklist_values.each do |sub_picklist_value|
            labels << sub_picklist_value.value
            sub_picklist_value.item_picklist_values.each do |item_value|
              labels << item_value.value
            end
          end
        end
      end
      timesheet_fields(labels)
      task_fields(labels, %w(ticket))
      task_custom_status(labels)
      if Account.current.features_included?(:itil_modules)
        task_fields(labels, %w(problem change release))
        labels.concat get_itil_labels
      end

      labels = labels.flatten.compact.map(&:to_s).uniq
      label_hash = labels.index_with { nil }

      Psych.dump(label_hash)
    end

    def read_s3_yml_file(attachment_record)
      CloudAdapter::Storage.read(attachment_record.content.path, attachment_record.content.bucket_name)
    end

    def cache_hash(lang)
      attachment_record = Itil::Attachment.translation_for(lang.to_s)
      return unless attachment_record
      lang_hash = read_s3_yml_file attachment_record
      lang_hash = Psych.load(lang_hash).with_indifferent_access
      module_names = lang_hash["module_names"]
      module_hash = I18n.t("module_names")
      unless module_names.nil?
        module_hash.each_key do |key|
          key_string = key.to_s
          if module_names[key_string].present?
            module_names[key_string.downcase] = module_names[key_string].downcase
          else
            module_names[key_string] = I18n.t("module_names.#{key_string}")
            module_names[key_string.downcase] = I18n.t("module_names.#{key_string.downcase}")
          end
        end
      end
      lang_hash["module_names"] = module_names
      lang_hash
    end

    def destroy_for(lang)
      attachment_record = Itil::Attachment.translation_for(lang)
      attachment_record&.destroy
    end

    def clear_cache(lang)
      MemcacheKeys.delete_from_cache(key(lang))
    end

    def mark_outdated!
      return unless enabled?
      BaseRedis.set_key(redis_key, Time.now.to_i)
    end

    def mark_all_updated!
      return unless enabled?
      BaseRedis.remove_key(redis_key)
    end

    def module_names
      if enabled? && Account.current.pirate_language? && I18n.locale.eql?(I18n.default_locale) && (module_names = Account.current.custom_translations_from_cache(I18n.locale)) && module_names["module_names"]
        return module_names
      end
      # Fallback to default locale english
      { "module_names" => I18n.t('module_names') }
    end

    def module_names_for_mobile
      if enabled? && Account.current.pirate_language? && I18n.locale.eql?(I18n.default_locale) && (module_names = Account.current.custom_translations_from_cache(I18n.locale)) && module_names["module_names"]
        return module_names
      end
      { "module_names" => load_all_default_module_names[I18n.locale] || I18n.t('module_names') }
    end

    def sanitize(obj)
      obj.each do |key, value|
        case value
        when Hash, Array
          then sanitize(value)
        else
          # .to_s to convert all types to strings. sanitize does a .empty? check on the passed arg
          obj[key] = RailsFullSanitizer.sanitize(value.to_s) unless value.nil?
          # .to_str cause of Sanitizer
          obj[key] = obj[key].to_str unless obj[key].nil?
        end
      end
    end

    def convert_to_string_io(custom_yml, lang)
      custom_yml = Psych.load(File.read(custom_yml)) if custom_yml.is_a?(Tempfile)
      # To support upload for module names only in english
      custom_yml.except!("module_names") if custom_yml.present? && custom_yml["module_names"].present? && !lang.eql?(I18n.default_locale.to_s)
      raise ArgumentError.new unless custom_yml.present?
      lang_hash = sanitize(custom_yml)
      Paperclip::StringioAdapter.new(StringIO.new(Psych.dump(lang_hash)))
    end

    def get_itil_labels
      labels = []
      %w(change problem release).each do |model|
        Account.current.safe_send("#{model}_fields_from_cache").each do |field|
          next if field.is_default_field?
          labels << field.label

          if field.field_type.eql?("nested_field")
            field.nested_fields.each do |nested_field|
              labels << nested_field.label
            end
          end

          next if Itil::ItilValidationHelper::DROP_FIELDS.exclude?(field.field_type)
          field.safe_send("#{model}_picklist_value_from_cache").each do |first_level|
            labels << first_level[:value]
            next unless first_level[:nested_options].present?
            first_level[:nested_options].each do |second_level|
              labels << second_level[:value]
              if second_level[:nested_options].present?
                second_level[:nested_options].each do |third_level|
                  labels << third_level[:value]
                end
              end
            end
          end
        end

        Itil::Status.get_status_from_cache(Account.current, model).each do |choice|
          labels << choice.name unless choice.is_default
        end
      end

      labels.concat Itil::ChangeTypeUtils.change_type_list_for_admin(Account.current).map { |ch_type| ch_type[:value] }
    end

    private

    def key(lang)
      MemcacheKeys.multi_key(:custom_translations, Account.current.id, lang)
    end

    def redis_key
      Redis::RedisKeys.key(:custom_translations, Account.current.id)
    end

    def get_custom_field_translations(field_label)
      lang_hash = Account.current.custom_translations_from_cache(I18n.locale)
      (lang_hash && lang_hash[field_label])
    end

    def timesheet_fields(labels)
      # we are getting the labels from the tt service time sheet form when advanced_time_tracking is enabled (MSP),
      # pls change the logic as necessary in tt_form_custom_field_labels as well if any changes are made
      return labels.concat(Account.current.tt_form_custom_field_labels) if Account.current.advanced_time_tracking?
      Account.current.time_sheet_form.custom_fields.each do |field|
        labels << field.label
        field.choices.each { |choice| labels << choice.value } if field.dropdown?
      end
    end

    def task_custom_status(labels)
      Itil::ItTask.permissible_taskable_types.each do |taskable_type|
        labels.concat(Account.current.task_statuses_from_cache(taskable_type.demodulize.downcase).map { |status| status.value if status.custom && status.active? }.compact) unless taskable_type == 'Project'
      end
    end

    def task_fields(labels, modules)
      modules.each do |module_name|
        Account.current.send("#{module_name}_task_form").custom_fields.each do |field|
          labels << field.label
          field.choices.each { |choice| labels << choice.value } if field.dropdown?
        end
      end
    end
  end
end

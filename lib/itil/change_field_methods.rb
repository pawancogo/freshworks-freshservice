module Itil::ChangeFieldMethods

  def placeholder
    CGI.unescapeHTML(field_options[:meta][:placeholder].to_s) if field_options.present? && field_options[:meta].present?
  end

  def level2_placeholder
    CGI.unescapeHTML(field_options[:meta][:level2_placeholder].to_s) if field_options.present? && field_options[:meta].present?
  end

  def level3_placeholder
    CGI.unescapeHTML(field_options[:meta][:level3_placeholder].to_s) if field_options.present? && field_options[:meta].present?
  end

  def helptext
    CGI.unescapeHTML(field_options[:meta][:helptext].to_s) if field_options.present? && field_options[:meta].present?
  end

  def hint
    helptext.present?
  end

  def parsed_field_options
    field_options
  end

  def field_options
    field_options = read_attribute(:field_options)
    return field_options if Thread.current[:sandbox_data_migration] || Thread.current[:account_clone]
    if field_type.eql?("default_change_type") && !field_options.present?
      {choices: Itil::ChangeConstants.types_hash}
    else
      # handling gracefully since some accounts has stale entries for field options column. We can remove this once migration was ran.
      begin
        JSON.load(field_options)&.deep_symbolize_keys
      rescue => e
          {}
      end
    end
  end

  def populate_users
    field_options.dig(:meta, :populate_users)
  end

  def field_options=(options)
    option_data = {}
    if Itil::ChangeConstants::FIELD_TYPES_FOR_CUSTOMIZABLE_CHOICES.include?(field_type)
    option_data[:choices] = options["choices"].each do|choice| choice["value"] = RailsFullSanitizer.sanitize(choice["value"])
    end
    end
    options['meta']['label_changed'] = true if options && options["meta"].present? && editable_label? && name.present? && (I18n.with_locale(:en) { I18n.t("itil.change.fields.#{name.to_s}") }) != read_attribute(:label)
    option_data.merge!(options) if !options.nil? && options["meta"].present?
    write_attribute(:field_options, option_data.to_json)
  end


  def choices=(c_attr)
    @choices = c_attr
  end

  def populate_choices
    return unless @choices
    if nested_field?
      #picklist_values.clear
      run_through_picklists(@choices, picklist_values, self)
    elsif("default_status".eql?(self.field_type))
      @choices.each_with_index{|attr,position| update_field_values(attr,position)}
    end
  end

  [:required , :editable, :visible].each do |elem|
    define_method("#{elem}_in_portal?") do
      field_options.dig(:meta, "#{elem}_in_portal".to_sym)
    end
  end
end

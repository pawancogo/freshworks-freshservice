#frozen_string_literal: true
class ServiceFormField
  include ::Formserv::FormField
  include FormService::EmpOnboardingControllerMethods
  include LookupFields::Constants
  include ::Formserv::ContentFieldMethods

  inherits_field field_choice_class: 'ServiceFormFieldChoice',
                 form_id: 'service_form_id'
  include LookupFields::LegacyConstants
  include ::Formserv::FormFieldOverridableMethods
  alias required_for_agent required
  before_save :trim_label, if: Proc.new { label.length > 255 || content_field? && field_options["content_name"].length > 255 }
  before_save :trim_content_details, if: -> { content_field? }
  before_save :validate_static_rich_text_field, if: Proc.new { content_field? && !id.present? }
  after_save :hard_delete, :if => :deleted?
  after_save :update_onboarding_field_data, if: Proc.new { section? }
  validate :lookup_field_params, if: Proc.new { !deleted && all_lookup_field? }
  before_save :bo_lookup_params, if: Proc.new { !deleted && all_lookup_field? && bo_lookup? }
  validate :multiselect_field_limit, if: Proc.new { multi_select_field? && !id.present? }
  # IF CUSTOM FILED OR SECTION FIELD -> DO NOT TRANSLATE

  [:label, :placeholder].each do |elem|
    define_method("#{elem}") do
      transl_key = name
      transl_key += "_placeholder" if elem == :placeholder
      return (name.blank? || (name =~ /^cf/) || section? || custom? || actor_field? || (elem.eql?(:placeholder) && FormService::Constants::ID_TO_TASK_FORM_MAP[instance_variable_get(:@parent_form)&.module_id])) ? instance_variable_get("@#{elem}") : I18n.t("js_translations.employee_onboarding.default_fields.#{transl_key}")
    end
  end

  # overriding field_methods.
  def populate_meta_data
    if content_field?
      self.name = 'cf_' + field_options['content_name'].parameterize('_')
      self.column_name = field_column_name
    elsif field_type == :custom_multi_select_dropdown || field_type == :custom_multi_lookup
      self.name = construct_msf_name
      self.column_name = compute_ms_column
    else
      super
      self.name = name_with_type if name.strip == 'cf_'
    end
  end

  def name_with_type
    "cf_#{field_type.to_s.sub('custom_', '')}_#{(Time.now.to_f * 100000).to_i}"
  end

  def construct_msf_name
    lbl_name = label.parameterize('_').gsub('-', '_')
    "msf_#{lbl_name.split('_').blank? ? (Time.now.to_f * 100000).to_i : lbl_name}"
  end

  def multi_select_dropdown_fields
    @parent_form&.active_fields.select { |field| field if field.multi_select_dropdown? }
  end

  def multi_select_fields_for_api
    @parent_form&.active_fields.each_with_object({}) { |field, hash| hash[field.name] = field if field.multi_select_dropdown? }
  end

  def multi_lookup_fields
    @parent_form&.active_fields.select { |field| field if field.multi_lookup_field? }
  end

  def multi_select_fields
    @parent_form&.active_fields.select { |field| field if field.multi_select_field? }
  end

  def compute_ms_column
    used_col_list = multi_select_fields.map(&:column_name).compact
    (MS_FIELDS - used_col_list).first
  end

  def actor_field?
    name.gsub('actor_', '').to_i != 0
  end

  def label=(value)
    return if value.empty?
      if content_field? && id.blank?
        @label = html_escape("<div id='#{name_with_type}'>") + value + html_escape('</div>')
      else
        @label = (name.blank? || (name =~ /^cf/) || section? || custom? || actor_field?) ? value.to_s : FIELD_LABEL_BY_NAME[name].to_s # prevent default field label update
      end
  end

  def lookup_field_params
    return if DATA_SOURCES_TOKEN_BY_KEY.key?(data_source) || bo_lookup?
    errors.add(:lookup_field, "Invalid data source for lookup field. Possible values #{DATA_SOURCES_TOKEN_BY_KEY.keys}")
  end

  def lookup_field?
    type == LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint]
  end

  def all_lookup_field?
    lookup_field? || multi_lookup_field?
  end

  def lookup_fields
    active_fields_with_section.select { |field| field if field.lookup_field? || field.multi_lookup_field? }
  end
  alias_method :all_lookup_fields, :lookup_fields

  def data_source
    return field_options[:data_source] if bo_lookup?
    field_options[:data_source].to_i
  end

  def bo_lookup?
    field_options[:data_source].to_s&.starts_with?("bo_") || false
  end

  def bo_lookup_params
    field_options[:bo_id] = field_options[:data_source].split('_').last
  end

  def bo_id
    return unless bo_lookup?
    field_options['bo_id']
  end

  def self.lookup_field_check(identifier)
    identifier.in?([LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]])
  end

  def placeholder=(value) # needs to be visited
    @placeholder = (name.blank? || (name =~ /^cf/) || section? || custom? || actor_field?) ? value : FIELD_PLACEHOLDER_BY_NAME[name]
  end

  # Please dont move inside module. Below is required to skip dependent fields validation
  def validate_choices?
    !dependent?
  end

  # Introduced for API readability. Actual field type should be used for updates and handled accordingly.
  def api_field_type
    if type.eql?(LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time]) && date_only?
      f_type = :custom_date
    elsif type.eql?(LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown]) && dependent?
      f_type = :nested_field
    else 
      f_type = field_type
    end
  end

  def onboarding_form_meta # track the field information inside form_data
    meta = [@label, type, name] # do not use label getter. will give the translated value
    field_attr = (field_options.keys & ["dependent", "date_only"]).first
    meta << field_attr if field_attr.present?
    meta
  end

  def as_json(_options = {}) #Overriding as_json super method might lead writing translated value on the formserv end
    self_json = super(_options)
    self_json['label'] = self.label
    self_json['placeholder'] = self.placeholder
    self_json
  end

  def priority_initialize params
    super
    params.replace({name: params.delete(:name), type: params.delete(:type)}.merge(params)) # ordering the required values to initialize first  
  end
  
  def active_fields# mimicking legacy method for custom section fields. Pending on formserv end
    self.fields.select { |f| f.deleted == false }
  end

  def active_fields_with_section
    construct_input_fields_with_section(active_fields)
  end

  def construct_input_fields_with_section(input_fields)
    all_fields = input_fields
    input_fields.select(&:has_section?).each do |section_field|
      all_fields.concat(section_field.fields.select { |field| field.deleted == false })
    end
    all_fields
  end

  def custom_required_fields
    self.fields.select { |f| f.deleted == false && f.custom && f.required }
  end

  def update_onboarding_field_data
      if parent_form
            # Delta migration handling
            actor_id = name.starts_with?('actor_') ? name.gsub('actor_', '') : PREV_ACTORS.invert[name.gsub("_form", '').to_sym]
            parent_form.form_data[:fields].delete_if{|f| f.split(".").first == "#{actor_id}"}
            fields = active_fields_with_section
            actor_form_fields = fields.each_with_object({}) { |field, h| h["#{actor_id}.#{field.id}"] = field.onboarding_form_meta }
            parent_form.form_data[:fields] = parent_form.form_data[:fields].merge!(actor_form_fields)
            parent_form.form_data_will_change!
            parent_form.update_columns(form_data: parent_form.form_data, updated_at: Time.current)
      end
  end
  
  def nested_levels
    n_levels = []
    self.nested_fields.each.with_index(2) do |nf,index|
      n_levels << { id: nf.id, label: nf.label, name: nf.name, level: index, required: nf.required,
          deleted: nf.deleted, parent_id: nf.parent_id }
    end
    n_levels
  end

  def dropdown?
     type == LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown] && !dependent?
  end

  def multi_dropdown?
    type == LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown] && !dependent?
  end

  def dropdown_check?
    dropdown? || multi_dropdown?
  end

  	def hard_delete
  		form = parent_form
		  if form
			  module_id = form.module_id
    	  SidekiqWorker.enqueue(FormservFieldsDelete,{:field_id => self.id, :column_name => self.column_name, :mod => FormService::Constants::FORM_MODULES.key(module_id) })
    	end
  	end

  	def parent_form
      @service_form ||= Account.current.service_forms.find_by(id: form_id)
	  end

    def eob_form
      @eob_form ||= Account.current.employee_onboarding_form
    end

    def multiselect_field_limit
      @service_form ||= Account.current.service_forms.find_by(id: form_id || eob_form.id)
      errors.add(construct_msf_name.to_sym, 'Max custom multiselect fields limit reached') if parent_form.present? && parent_form.active_fields.select { |field| field if field.multi_select_field? }&.count >= MULTISELECT_FIELD_LIMIT
    end

  # rubocop:disable Naming/PredicateName
  def has_section?
    field_options[:isSection].present?
  end
  # rubocop:enable Naming/PredicateName

  def offboarding_form_meta
    meta = [@label, type, name] # do not use label getter. will give the translated value
    field_attr = (field_options.keys & %w[dependent date_only]).first
    meta << field_attr if field_attr.present?
    meta
  end
end

class Pom::PurchaseOrderForm < ServiceForm
  include ::Formserv::FormFieldCentralMethods
  include ::UtilityConcerns::CentralService
  include ::FormFieldConcerns::FormConfiguration

  belongs_to :account

  xss_sanitize only: [:name, :service_form_id], plain_sanitizer: [:name, :service_form_id]

  # BELOW CUSTOM_DB_COLUMN IS ACROSS THE SECTION LEVEL. Pending on Formserv end
  CUSTOM_DB_COLUMNS = {
      varchar_255: { column_name: 'cf_blob',     column_limits: 0 },
      integer_11:  { column_name: 'cf_number',   column_limits: 30  },
      text:        { column_name: 'cf_blob',     column_limits: 0  },
      decimal:     { column_name: 'cf_decimal',  column_limits: 10  },
      date:        { column_name: 'cf_date',     column_limits: 10  },
      tiny_int_1:  { column_name: 'cf_boolean',  column_limits: 10  }
  }.freeze

  CUSTOM_FIELDS_SUPPORTED = [
      :custom_text,
      :custom_paragraph,
      :custom_dropdown,
      :custom_number,
      :custom_checkbox,
      :custom_decimal,
      :custom_url,
      :custom_date
  ].freeze

  CUSTOM_BLOB_DB_COLUMNS = {
      varchar_255: [{ column_name: 'cf_blob', start_index: 1 , column_limits: 50 }],
      text: [{ column_name: 'cf_blob', start_index: 101 , column_limits: 10 }]
  }.freeze

  FS_CUSTOM_LEGACY_FIELD_TYPES = [
      [:custom_text,            :varchar_255,  1001, 'text'],
      [:custom_dropdown,        :integer_11,   1003, 'number'],
      [:custom_number,          :integer_11,   1004, 'number'],
      [:custom_checkbox,        :tiny_int_1,   1006, 'boolean'],
      [:custom_paragraph,       :text,         1008, 'text'],
      [:custom_date,            :date,         1018,  nil],
      [:custom_url,             :varchar_255,  1009,  nil],
      [:custom_decimal,         :decimal,      1010, 'decimal']
  ].freeze

  CUSTOM_METADATA_VALUES = {}

  FORM_OPTIONS = {
      unique_attributes: 'name, label'
  }.freeze

  acts_as_form field_class: 'Pom::PurchaseOrderFormField',
               form_id: 'purchase_order_form_id',
               legacy_field_types_support: true,
               custom_legacy_field_types: FS_CUSTOM_LEGACY_FIELD_TYPES

  def default_fields
    active_fields.select{|cf| !cf.custom? }
  end

  def custom_fields
    active_fields.select{|cf| cf.custom? }
  end

  def custom_non_dropdown_fields
    custom_fields.select{|cf| cf.field_type != :custom_dropdown }
  end

  def custom_dropdown_fields
    custom_fields.select{|cf| cf.field_type == :custom_dropdown }
  end

  def custom_dropdown_field_choices
    custom_dropdown_fields.each_with_object({}) { |f,res|  res[f.name.to_sym] = f.choices.map(&:id) }
  end

  def custom_checkbox_fields
    custom_fields.select { |c| c.field_type == :custom_checkbox }
  end

  def field_id_to_column_name
    @field_id_to_column_name ||= custom_dropdown_fields.each_with_object({}) { |f, res|  res[f.id] = f.column_name }
  end

  def form_options
    fields_initialize if form_exists? && !@form_options
    @form_options ||= self.class.const_defined?(:FORM_OPTIONS) ? self.class::FORM_OPTIONS : {}
  end

  private

  def config_field_module_type
    :PurchaseOrderFieldConfiguration
  end
end

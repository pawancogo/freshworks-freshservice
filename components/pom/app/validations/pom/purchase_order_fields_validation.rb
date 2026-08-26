class Pom::PurchaseOrderFieldsValidation < ApiValidation

  attr_accessor :id, :default, :position, :deleted, :required, :label, :placeholder, :type, :field_options, :fields, :dom_type, :custom, :choices

  validates :id, data_type: {rules: String}, required: false, allow_nil: true
  validates :position, required: true, allow_nil: false
  validates :deleted, data_type: {rules: 'Boolean'}, required: false, allow_nil: true #
  validates :required, data_type: {rules: 'Boolean'}, required: false, allow_nil: true #
  validates :label, data_type: {rules: String}, required: true, allow_nil: false
  validates :placeholder, data_type: {rules: String}, required: false, allow_nil: false
  validates :type, custom_numericality: {only_integer: true, greater_than_or_equal_to: 1000, message: :invalid_type}, allow_nil: false
  validates :type, custom_numericality: {only_integer: true, less_than_or_equal_to: 1022, message: :invalid_type}, allow_nil: false
  validates :field_options, data_type: {rules: Hash}, allow_nil: true
  validates :fields, data_type: {rules: Array}, allow_nil: true
  validates :dom_type, data_type: {rules: String}, allow_nil: false
  validates :choices, data_type: {rules: Array}, required: false, allow_nil: true
  validates :default, data_type: {rules: 'Boolean'}, required: true, allow_nil: false
  validates :custom, data_type: {rules: 'Boolean'}, required: true, allow_nil: false
  validate :custom_default_equality_check
  validate :default_label_check

  def initialize(request_params, existing_field_names)
    @params = request_params
    @names = existing_field_names
    super(request_params, nil, false)
  end

  def default_label_check
    converted_label = @params[:label].strip.parameterize('_')
    errors.add(@params[:label], "#{@params[:label]} - Name already exists.") if @names.include?(converted_label) && @params[:id].nil?
  end

  def custom_default_equality_check
    # dont allow both `custom` and `default` to be false
    # If you pass true for both , Form service will give priority to custom: true
    unless @custom || @default
      errors.add(:base, "custom and default can't be same")
    end
  end

end

class ReorderUtilityValidation < ApiValidation

  attr_accessor :reorderlist, :reordered_items, :initial_items_position

  def initialize(request_params, item = nil, allow_string_param = false, is_reordered_items_provided = false)
    super(request_params, item, allow_string_param)
    @is_reordered_items_provided  = is_reordered_items_provided
  end

  validates :reorderlist, required: true, data_type: { rules: Hash }
  validates :reordered_items, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0, required: true } }, presence: true, if: -> { @is_reordered_items_provided }
  validates :initial_items_position, required: true, data_type: { rules: Hash }, if: -> { @is_reordered_items_provided }
  validate :validate_hash_value, if: -> { errors[:reorderlist].blank? }

  private

  def validate_hash_value
    errors.add(:reorderlist, "position should be of type positive integer") unless @reorderlist.values.all? {|i| i.is_a?(Integer) && i > 0 }
  end

  def set_instance_variables(request_params)
    request_params.each_pair do |key, value|
      instance_variable_set(:"@#{key}", value)
    end
  end

end
# frozen_string_literal: true
class ExportValidation < ApiValidation
  attr_accessor :format, :date_filter, :export_fields, :custom_fields, :start_date, :end_date, :data_hash, :advanced_data_hash

  validates :format, data_type: { rules: String, required: true }
  validates :date_filter, data_type: { rules: Integer, required: true }
  validates :export_fields, data_type: { rules: Hash, required: true }
  validates :custom_fields, data_type: { rules: Hash, required: true, allow_blank: true }
  validates :data_hash, data_type: { rules: Array, allow_nil: true }, array: { data_type: { rules: Hash } }
  validates :advanced_data_hash, data_type: { rules: Hash, allow_nil: true }, hash: { all: { data_type: { rules: Array } }, any: { data_type: { rules: Array } } }
  validates :date_filter, custom_inclusion: { in: TicketConstants::CREATED_BY_KEYS_BY_TOKEN.values }
  validates :start_date, :end_date, data_type: { rules: String, required: true }, if: :custom_date_filter?
  validates :start_date, :end_date, date_time: true, if: :date_presence?

  def initialize(params)
    self.skip_hash_params_for_parameters = ['custom_fields']
    super(params)
  end

  def custom_date_filter?
    date_filter.eql?TicketConstants::CREATED_BY_KEYS_BY_TOKEN[:custom_filter]
  end

  def date_presence?
    start_date.present? && end_date.present?
  end
end

# frozen_string_literal: true

class Cmdb::ProductsExporter < Export::ItilExporter
  include Cmdb::CmdbHelper
  include FormatDates

  private

  def initialize(export_params)
    set_current_account
    super export_params
  end

  def set_current_account
    @account = Account.current
  end

  def batch_process(headers, include_association = [])
    @account.itil_products.find_in_batches do |items|
      add_to_records(headers, items)
    end
  end

  def export_fields
    csv_headers = Itil::ItilModelExtension.product_csv_headers
    csv_headers.flat_map { |i| i }
  end

  def add_to_records(headers, items)
    @no_export_data = false
    @records ||= []
    ActiveRecord::Associations::Preloader.new(records: Array(items), associations: []).call

    items.each do |item|
      record = []
      headers.each do |val|
        value = val.split("__")
        val = value.last
        data = item.send(val)
        case val
          when "status"
            data = Itil::Product::STATUS_NAMES_BY_KEY[data.to_i]
          when "acq_mode"
            data = Itil::Product::MODE_NAMES_BY_KEY[data.to_i]
          when "depreciation_id"
            data = @account.cmdb_depreciations.find(data.to_i).try(:name) if data
          when "ci_type"
            data = data.label if data
        end
        record << escape_html(strip_formula_injection(data))
      end
      @records << record
    end
  end
end

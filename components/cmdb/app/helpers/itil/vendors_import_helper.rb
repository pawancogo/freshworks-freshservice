# frozen_string_literal: true

module Itil::VendorsImportHelper
  def to_hash(rowarray)
    array_hash = ([nil] + rowarray).inject([]) { |o, e| o << [e, o.size - 1] }
    array_hash[0] = ["...", ""]
    array_hash
  end

  def get_csv_headers
    raw @rows[0].map { |e| e.downcase.strip }.to_json
  end

  def get_vendor_fields
    default_vendor_fields = @default_fields.map { |e| (I18n.t("itil.vendor_fields.default_label.#{e.name}")).downcase.strip }
    custom_vendor_fields = @custom_fields.map { |e| e.label.downcase.strip }
    raw((default_vendor_fields + custom_vendor_fields).to_json)
  end

  def warning_msg
    I18n.t("itil.vendors.import_warning_without_duplicate_field")
  end
end

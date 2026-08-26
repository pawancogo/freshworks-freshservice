# frozen_string_literal: true

module Itil::ProductsImportHelper
  include Cmdb::CmdbHelper

	def to_hash(rowarray)
    array_hash = ([nil] + rowarray).inject([]) { |o, e| o << [e, o.size - 1] }
    array_hash[0] = ["...", ""]
    return array_hash
   end

  def get_csv_headers
    raw @rows[0].map { |e| e.downcase.strip }.to_json
  end

  def get_product_fields
    default_product_fields = @default_fields.map { |e| (I18n.t("export_data.fields.products.#{e}")).downcase.strip }
    raw default_product_fields.to_json
  end

  def warning_msg
    I18n.t(ci_type_to_asset_type("js_translations.cmdb.import_warning_without_duplicate_field"))
  end

  def get_match_by_options
    [[I18n.t('itil.product.name'), "name"], [I18n.t('itil.product.product_list.manufacturer'), "manufacturer"]]
  end
end

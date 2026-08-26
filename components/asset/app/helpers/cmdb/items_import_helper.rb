module Cmdb::ItemsImportHelper
  include Cmdb::CmdbHelper
  include Cmdb::ImportHelper

   def get_asset_fields
   		default_asset_fields = @default_fields.map { |e| ((e == 'display_name') ? I18n.t('ci_type_fields.default_name') : I18n.t("export_data.fields.ci.#{e}")).downcase.strip }
   		ci_type_asset_fields = @ci_type_fields.map { |e| e[:ci_field].map { |ie| [ie.label.downcase.strip, ie.nested_fields.map { |ine| ine.label.downcase.strip }] unless ie.health_field? } }.flatten.compact
   		raw (default_asset_fields + ci_type_asset_fields).to_json
   end

  def warning_msg
    case 
      when Cmdb::CmdbConstants::CI_TYPES[:hardware] == @ci_type.root.ref_id
        I18n.t(ci_type_to_asset_type("js_translations.cmdb.import_warning_with_duplicate_field"), :field => I18n.t('cmdb.import.serial_number') )
      when @ci_type.is_aws?
        ci_type_fields = @ci_type.get_path_fields
        uniq_field = ci_type_fields.map { |e| e[:ci_field] }.flatten.select { |t| ["default_volume_id","default_instance_name","default_instance_id"].include? t.field_type}.first
        uniq_field ? I18n.t(@ci_type.is_ebs? ? ci_type_to_asset_type("cmdb.import_warning_ebs") : ci_type_to_asset_type("cmdb.import_warning_aws_child"), :field => "#{uniq_field.label}" ) : I18n.t(ci_type_to_asset_type("cmdb.import_warning_aws"))
      else
        I18n.t(ci_type_to_asset_type("js_translations.cmdb.import_warning_without_duplicate_field"))
    end
  end

  def get_match_by_options
    unless @ci_type.is_aws?
      option_list = [[I18n.t('ci_type_fields.default_name'), "name"], [I18n.t('cmdb.import.asset_tag'), "asset_tag"]]
      (@ci_type.is_hardware? ? [[I18n.t('cmdb.import.serial_number'), 'serial_number']] : [['...', '']]).concat(option_list)
    end
  end

end

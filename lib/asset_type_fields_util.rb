# frozen_string_literal: true
module AssetTypeFieldsUtil
  def self.seed_ci_fields(cmdb_cloud_field_data, parent_types, account)
    Cmdb::CiTypeField.seed_many(:account_id, :name, :ci_type_id,
                                cmdb_cloud_field_data.map do |f|
                                  parent_ci_name = CloudDiscoverySeedMethods.ci_name(f[:parent_name], account.id)
                                  ci_type_id = parent_types[parent_ci_name].id
                                  f_name = "#{f[:name].gsub(/\s/, '_').gsub(/\W/, '').downcase}"
                                  {
                                    name: "#{f_name}_#{ci_type_id}",
                                    label: f[:label],
                                    description: f[:description],
                                    field_type: "default_#{f_name}",
                                    position: f[:position],
                                    required: f[:required],
                                    table_name: f[:table_name],
                                    column_name: f[:column_name],
                                    ci_type_id: ci_type_id,
                                    choices: f[:choices],
                                    col_type: f[:col_type],
                                    account_id: account.id,
                                    field_options: f[:field_options]
                                  }
                                end
    )
  end
end

# frozen_string_literal: true
module Archive
  module Core
    class Entity < Archive::Core::Base
      include Archival::LegoUtil

      # prepare archive entity body by looping all associations.
      # creates lego record and update the lego mapping in FS end.
      def create_archive_entity(entity)
        association_data  = create_archive_entity_body(entity)
        lego_record = add_lego_record(entity, association_data)
        if lego_record && lego_record.errors.messages.empty?
          return update_mapping_entry_in_fs(entity, lego_record)
        end
        false
      end

      # loops through all associations and serializes them
      def create_archive_entity_body(entity)
        Sharding.run_on_replica do
          arhive_entity_association_hash = {}
          associations_to_serialize.each do |association_name|
            model_association = if associations_scope.key?(association_name)
              entity.safe_send(associations_scope[association_name])
            else
              entity.safe_send(association_name)
            end
            next unless model_association
            model_data_hash = model_association.as_json[model_association.class.name.demodulize.underscore]
            remove_keys = []
            # converting column_names to field ID to store in lego. Helps us even if field deleted from FS end
            model_data_hash.each do |col_name, value|
              remove_keys.push(col_name) if @colnameVsfieldIds[col_name] || value.nil?
              if Import::CustomField::JSON_FIELD_DATA_COLUMNS.include?(col_name)
                field_col_json = model_data_hash[col_name]
                field_id_json = field_col_json.each_with_object({}) do |(text_col_name, text_col_value), field_id_json|
                  field_id = @colnameVsfieldIds[text_col_name]
                  field_id_json[field_id] = text_col_value if field_id
                end
                model_data_hash[col_name] = field_id_json
              end
            end
            remove_keys.each do |col_name|
              field_id = @colnameVsfieldIds[col_name]
              model_data_hash[field_id] = model_data_hash[col_name] if field_id
              if @nestedVsParentCols[field_id]
                #for nested fields
                model_data_hash[:nested_fields] ||= {}
                @nestedVsParentCols[field_id].each do |nested_id, nested_col_name|
                  model_data_hash[:nested_fields][nested_id] = model_data_hash[nested_col_name]
                  model_data_hash.delete(nested_col_name)
                end
              end
              model_data_hash.delete(col_name)
            end
            arhive_entity_association_hash[association_name] = model_data_hash
          end
          arhive_entity_association_hash
        end
      end

      def update_mapping_entry_in_fs(entity, lego_record)
        # can be overridden for individual entity
      end
      
      # modify entity association
      def modify_archive_entity_association(entity)
        modify_association(entity, entity.class.name, archive_model, entity.class.table_name.to_sym)
      end

      def delete_entity_from_fs(entity)
        mysql_table_delete(entity.class.table_name, entity.id, entity.account_id)
      end

      def handle_platform_dependency
        #can be overridden for individual entity
      end

    end
  end
end

# frozen_string_literal: true

# Data type seeding rules:
# - New customers + new pre seed templates                    -> Yes (set data types)
# - Existing customers + pre seeded templates not yet linked  -> Yes (set data types)
# - Existing customers + pre seeded templates already mapped  -> No  (skip: template is mapped to a catalog item)
class SeedDocumentTemplateFormFieldTypes < ActiveRecord::Migration[6.1]
  shard :none

  SEED_DATA = DocumentTemplateFormFieldTypesSeedData::SEED_DATA
  TYPE_MAP = DocumentTemplateFormFieldTypesSeedData::TYPE_MAP
  LOOKUP_DATA_SOURCE = DocumentTemplateFormFieldTypesSeedData::LOOKUP_DATA_SOURCE

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          account.make_current
          count = execute_migration_code(account)
          Rails.logger.info("SeedDocumentTemplateFormFieldTypes: updated #{count} templates for account #{account.id}")
        rescue => e
          Rails.logger.error("SeedDocumentTemplateFormFieldTypes: failed for account #{account.id}: #{e.message}")
        end
      end
    end
  end

  def self.down
    # irreversible
  end

  def self.execute_migration_code(account)
    count = 0
    valid_seed = SEED_DATA.reject { |row| row[2].to_s.strip.blank? }
    seed_by_workspace = valid_seed.group_by { |row| row[0] }

    seed_by_workspace.each do |workspace_name, rows|
      workspace = account.workspaces.find_by(name: workspace_name)
      next unless workspace

      workspace.make_current
      by_template = rows.group_by { |row| row[1] }

      by_template.each do |template_name, template_rows|
        template = workspace.document_templates.find_by(name: template_name)
        next unless template

        if template_mapped_to_catalog_item?(template, account)
          next
        end

        begin
          DocumentGenerator::FormHelper.sync_default_form(template) unless template.form.present?
          form = template.reload.form
          next unless form

          label_to_row = build_label_to_row(template_rows)
          form.fields.each do |field|
            row = label_to_row[field.label] || label_to_row[normalize_label_for_match(field.label)]
            next unless row

            _ws, _template, _label, data_type, display_name = row
            data_type_norm = data_type.to_s.strip.downcase
            type_key = TYPE_MAP[data_type_norm]
            next unless type_key
            type_id = DocumentTemplateForm::NAME_TO_TYPE[type_key]
            update_attrs = { type: type_id }

            if type_key == :lookup
              ds_token = LOOKUP_DATA_SOURCE[data_type_norm]
              next unless ds_token

              ds_id = ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[ds_token]
              display_attr = (display_name.present? && display_name != '-') ? display_name.strip : 'name'
              update_attrs[:field_options] = (field.field_options || {}).symbolize_keys.merge(
                data_source: ds_id.to_s,
                link: DocumentTemplateForm::LOOKUP_CHOICES_LINK,
                display_attribute: display_attr
              )
            end

            form.update_field(field.id, update_attrs, false)
          end
          form.save!
          count += 1
        rescue => e
          Rails.logger.error("SeedDocumentTemplateFormFieldTypes: template #{template_name} account #{account.id}: #{e.message}\n#{e.backtrace.first(5).join("\n")}")
        end
      end
    end

    count
  end

  def self.template_mapped_to_catalog_item?(template, account)
    Catalog::Item.exists?(template_id: template.id, account_id: account.id)
  end

  def self.normalize_label_for_match(label)
    DocumentTemplateFormFieldTypesSeedData.normalize_label_for_match(label)
  end

  def self.build_label_to_row(template_rows)
    DocumentTemplateFormFieldTypesSeedData.build_label_to_row(template_rows)
  end
end
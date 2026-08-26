class Cmdb::NestedField < ApplicationRecord
    include Itil::SaveModelChanges
    include Itil::FactoryReports::SchemaChangePublisher
    include ::UtilityConcerns::CentralService
    include ::InstanceManagementConcerns::SandboxConcern
    include ::InstanceManagementConcerns::ApiNameGenerator
    include ::InstanceManagement::ConfigurationConcern

    self.table_name = "cmdb_nested_fields"
    xss_sanitize :only => [:label], :plain_sanitizer => [:label]

  	belongs_to_account
  	belongs_to :ci_type_field, :class_name => "Cmdb::CiTypeField"

    validate :check_field_limit, on: :create, unless: :default_field?
  	validates_presence_of :name
  	validates_uniqueness_of :name, :scope => [:account_id]

    alias_attribute :configuration_label, :label
    alias_attribute :field_name, :name

    central_publishable central_target: :nested_field, blueprint: Asset::NestedFieldBlueprint  

    handle_sandbox_operation parent_module: 'cmdb/ci_type_field', parent_column: :ci_type_field_id
    populate_api_name api_name_generator: ->(instance) { instance.safe_send(:format_api_name) }
    validates_length_of :name, :label, maximum: ApiConstants::MAX_LENGTH_STRING

    def dom_type
      "dropdown_blank"
    end

    def ci_type_id
      ci_type_field&.ci_type_id
    end

    def ci_type
      ci_type_field&.ci_type
    end

    def check_field_limit
      return true unless perform_validation_for_esm_sb?
      used_column_list = used_columns
      used_column_list.delete_at(used_column_list.index(column_name)) if column_name
      available_columns = Cmdb::CiTypeField::FIELD_COLUMN_MAPPING[ci_type_field.col_type][1] - used_column_list
      if available_columns.blank?
        errors.add(:base, I18n.t("custom_fields.limit_reached"))
        return
      end
      self.table_name = "cmdb_ci_level_#{ci_type_field.ci_type.depth}_fields"
      return if column_name.present? && available_columns.include?(column_name)

      self.column_name = available_columns.first
    end

    def used_columns(field_details = {})
      custom_fields = ci_type_field.ci_type.all_ci_type_fields.includes(:all_nested_fields).where(col_type: Cmdb::CiTypeField::FIELD_COLUMN_MAPPING[ci_type_field.col_type][0])
      custom_fields.inject([]) do |result, field|
          result << field.column_name
          if field.field_type.to_sym == :nested_field
            result << field.nested_fields.map(&:column_name)
            field_details[:deleted] = true if field.nested_fields.map(&:deleted).include?(true)
          end
          field_details[:deleted] = true if field.deleted
          result.flatten.compact
       end || []
    end

    def perform_validation_for_esm_sb?
      (Thread.current[:sandbox_sync] && Account.current.sandbox_assets?) || (Account.current.is_sandbox? && Workspace.multi_workspace_mode? && column_name.blank? && table_name.blank?)
    end

    def default_field?
      ci_type_field.is_default_field?
    end

    def schedule_reset_job
      args = {
        :nested_field_id => self.id,
        :col_array => [self.column_name],
        :dom_type => self.dom_type
      }
      SidekiqWorker.enqueue(NullifyCustomFields::CiType,args)
  	end

    def parse_model_changes(_changes)
      _changes.delete(:table_name)
      _changes
    end

    # Sandbox sync callback
    def trigger_sb_post_callback
      publish_schema_changes_to_factory_reports
      trigger_sb_central_changes
    end

    def trigger_sb_central_changes
      collect_model_changes_v2
      push_to_central_v2
    end

    def im_visibility
      false
    end

    def im_parent
      ci_type_field
    end
    alias_method :im_dependency_root, :im_parent

    def config_module_type
      :AssetTypeFieldConfiguration
    end

    private

    def format_api_name
      [ci_type_field&.api_name, trim_api_name(name.split('_')[0..-2].join('_'), length: 58)].compact.join(API_NAME_MODULE_SEPARATOR)
    end
end

# frozen_string_literal: true
module Cloud
  class AssetsExportController < ExportV2Controller
    include DefaultLocaleConcern
    include CloudConstants
    include Cmdb::CmdbHelper

    skip_before_action :build_object, only: [:create]
    before_action :validate_export_privilege, only: [:create]
    before_action :validate_params, :populate_export_params, :set_date_filter, only: [:create]

    def create
      if limit_exceeded?
        Rails.logger.info("Asset Export - exceeded limit for user : #{current_user.id}, Account : #{Account.current.id}")
        notice_message = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('export_data.ci_export.reached_limit'))
      else
        notice_message = I18n.t('export_data.ci_export.info')
        enqueue_job params
      end
      @response_data = { message: notice_message }
      render '/response'
    end

    private

    def feature_name
      FeatureConstants::CMDB
    end

    def limit_exceeded?
      pending_exports = current_user.data_exports.of_type(:ci).where('status != ? AND created_at >= ?', DataExport::EXPORT_STATUS[:completed], (Time.zone.now - 24.hours).utc).count
      pending_exports >= DataExport::TICKET_EXPORT_LIMIT
    end

    def validate_params
      params[cname] = params[cname].permit(*ApiConstants::DEFAULT_INDEX_FIELDS, *CloudConstants::CLOUD_EXPORT_PERMISSIBLE_FIELDS)
      @filter = ExportValidation.new(params[cname], nil, true)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
      @ci_type = @filter.ci_type
    end

    def populate_export_params
      params.merge!({
                      ci_type_id: @ci_type.id,
                      format: export_format,
                      subtree: include_subtree?,
                      data_hash:  data_hash_for_export,
                      export_fields:  transform_export_fields(params[cname][:fields]),
                      export_mode: export_mode,
                      exporter_type: :ci,
                      export_type: :ci,
                      filter_view_metadata: transform_filter_view_metadata,
                      client_ip: Thread.current[:client_ip]
                    })
    end

    def data_hash_for_export
      alter_field_names_in_filter_condition(params[cname][:filters]) if params[cname][:filters].present?
      params[cname][:filters]&.reject { |filter| filter[:condition] == 'ci_type_id' } if params[cname][:ci_type_id].blank?
    end

    def transform_filter_view_metadata
      filter_view_metadata = JSON.parse(params[cname][:filter_view_metadata])
      filter_view_metadata[:view_id] = CloudConstants::EXPORT_VIEW_ID_MAPPER[filter_view_metadata['view_id']]
      filter_view_metadata.to_json
    end

    def export_mode
      params[cname][:export_mode]
    end

    def export_format
      params[cname][:format] || 'csv'
    end

    def include_subtree?
      params[cname][:include_subtypes] || false
    end

    def transform_export_fields(fields)
      default_fields = []
      type_fields = []
      fields.each do |field|
        field.key?(:type_field_id) ? type_fields << field[:name] : default_fields << CloudConstants::EXPORT_FIELDS_MAP[field[:name]&.to_sym]
      end
      export_fields = transform_default_fields(default_fields)
      export_fields['department_name'] = I18n.t('problem_fields.fields.department_msp') if export_fields.key?('department_name') && msp_enabled?
      export_fields[:levelfields] = transform_type_fields(type_fields) if type_fields.present?
      export_fields
    end

    def transform_default_fields(default_fields)
      Itil::ItilModelExtension.ci_csv_headers.select { |header| default_fields.include?(header[:value]) }.map { |header| [header[:value], header[:label]] }.to_h
    end

    def transform_type_fields(type_fields)
      transformed_type_fields = {}
      @ci_type.path_field_objs.each do |field|
        transformed_type_fields[field.name] = field.label if type_fields.include?(field.name)
        if field.field_type == 'nested_field'
          field.nested_fields.each do |nested_field|
            transformed_type_fields[nested_field.name] = nested_field.label if type_fields.include?(nested_field.name)
          end
        end
      end
      transformed_type_fields
    end

    def validate_export_privilege
      filter_hash = params[cname][:filters].presence || []
      validator = Cmdb::ExportCiRoleValidation.new
      ws_id = validator.extract_workspace_id(filter_hash)

      access_denied and return unless validator.valid?(ws_id)
    end
  end
end

# frozen_string_literal: true
module Release
  class PersonalisedColumnsViewsController < Itil::ColumnViewsController
    before_action :api_set_locale

    # added a dummy controller for privilege

    def cname
      params[:type].downcase
    end

    def sanitize_columns
      return false unless mandatory_columns_present?
      super
    end

    def fetch_table_default_fields
      format_fields default_table_ui_columns
    end

    def default_table_ui_columns
      columns = ember_view? ? Itil::ApiReleaseConstants.release_table_ui_columns : Itil::ApiItilConstants::RELEASE_TABLE_UI_COLUMNS
      if Account.current.workload_management_enabled?
        columns |= ember_view? ? Itil::ApiReleaseConstants.workload_table_ui_columns : Itil::ApiItilConstants::RELEASE_WORKLOAD_TABLE_UI_COLUMNS
      end
      columns |= Itil::ApiReleaseConstants.release_filters_v2_columns if ember_view?
      return columns unless Workspace.multi_workspace_mode?
      columns | (ember_view? ? Itil::ApiReleaseConstants.workspace_table_ui_columns : Itil::ApiItilConstants::RELEASE_WORKSPACE_TABLE_UI_COLUMNS)
    end

    def blueprint_view
      :release_table_headers
    end

    def ember_view?
      return @ember_enabled if defined?(@ember_enabled)
      @ember_enabled = ember_source? && !request.path.include?('api/_/release_personalised_columns_views')
    end

    def sortable_custom_field_type?(field)
      ::Itil::ApiReleaseConstants::SORTABLE_CUSTOM_FIELDS_TYPES.include?(field.field_type.to_sym)
    end

    def add_category_sort_attributes(hsh, field)
      hsh[:is_sortable], hsh[:sort_key] = true, field[:name]
    end
  end
end

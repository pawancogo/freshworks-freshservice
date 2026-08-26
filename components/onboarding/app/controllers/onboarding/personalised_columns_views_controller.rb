  # frozen_string_literal: true

  module Onboarding
    class PersonalisedColumnsViewsController < ::PersonalisedColumnsViewsController
      include Onboarding::TableViewMethods
      before_action :api_set_locale, only: [:show, :save]
      before_action :require_feature

      private

      def cname
        'onboarding_request'
      end

      def fetch_all_fields
        @header_fields = []
        @selected_columns = @personalised_columns_view.present? ? @personalised_columns_view.data_set['columns'].symbolize_keys! : {}
        @frozen_columns = @personalised_columns_view.present? ? @personalised_columns_view.data_set['frozen_columns'] : nil
        @header_fields.concat(fetch_table_default_fields)
        fetch_position_and_selected if @personalised_columns_view
        @header_fields += fetch_cust_fields
      end

      def default_table_ui_columns
        Onboarding::ApiOnboardingConstants.table_ui_columns
      end

      def fetch_cust_fields
        table_custom_fields.each_with_object([]) do |field, res|
          hash = build_field_hash(field)
          res << hash
        end
      end

      def build_field_hash(field)
        position = @selected_columns[field.name.to_sym]
        hash = {
          name: field.name,
          label: CGI.unescapeHTML(field.label),
          selected: !!position,
          position: position,
          field_type: ::ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[field.type],
          custom: true,
          frozen: frozen?(field.name),
        }
        hash[:key] = "custom_fields.#{field.name}"
        nested_fields = exclude_custom_fields(field.fields)
        fetch_nested_fields(nested_fields, hash)
        hash
      end

      def fetch_nested_fields(fields, hash)
        fields.each do |nf|
          hash[:nested] ||= []
          position = @selected_columns[nf.name.to_sym]
          selected = !!position
          hash[:selected_child_position] = position if hash[:selected]
          fetch_nested_field(hash, nf, position, selected)
        end
      end

      def sanitize_columns
        return false unless mandatory_columns_present?
        return false unless columns_within_limit?
        possible_columns = build_possible_columns_list
        return params_hash(params)[:columns].all? { |column_name, _v| possible_columns.include?(column_name) }
      end

      def columns_within_limit?
        (params[:columns].keys - sideload_columns).size <= Onboarding::ApiOnboardingConstants::ONBOARDING_COLUMNS_LIMIT
      end

      def build_possible_columns_list
        possible_columns = []
        custom_fields = table_custom_fields&.map(&:name)
        possible_columns.concat(custom_fields) if custom_fields.present?
        nested_fields = table_nested_fields&.map(&:name)
        possible_columns.concat(nested_fields) if nested_fields.present?
        possible_columns.concat(non_custom_fields)
        possible_columns.uniq!
        possible_columns
      end

      def mandatory_columns_present?
        params[:columns].present? && params[:columns].key?('subject') && params[:columns].key?('display_id')
      end

      def personalised_column_view_name
        :onboarding_request_table_ui_headers
      end

      def non_custom_fields
        Onboarding::ApiOnboardingConstants.default_column_names.keys.map(&:to_s)
      end

      def render_fields
        render_view(PersonalisedColumnsViewBlueprint, @header_fields, 200, view: personalised_column_view_name, root: :headers)
      end

      def ember_view?
        true
      end

      # Activity Center - To do
      # Remove this method once the ACL is implemented for onboarding activity center
      def allowed_to_access?
        return (any_workspace_privilege?(:view_all_onboarding_requests) || current_user&.onboarding_user?)
      end

      def any_workspace_privilege?(privilege)
        current_user&.user_workspaces(privilege).present?
      end
    end
  end

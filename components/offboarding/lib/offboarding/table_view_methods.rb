# frozen_string_literal: true
module Offboarding
  module TableViewMethods
    include ::EobConcerns::ListViewMethods

    def customized_columns
      Offboarding::ApiOffboardingConstants.default_column_names
    end

    def default_columns
      Offboarding::ApiOffboardingConstants.default_selected_columns
    end

    def table_name
      'offboarding_requests'
    end

    def filter_name
      "all".freeze
    end

    def filter_type
      "Offboarding::Filters::CustomRequestFilter"
    end

    def load_association
      [:ticket, :requester]
    end

    def customised_labels_for_default_fields
      RequestStore.store[:offboarding_request_default_field_labels] ||= begin
        default_table_ui_columns.each_with_object({}) do |field, result|
          result[field[:name].to_sym] = I18n.t("js_translations.employee_offboarding.request_fields.#{field[:label].downcase.tr(" ", "_")}", default: field[:label])
        end
      end
    end

    def fetch_field_label(field)
      field_name_to_label = customised_labels_for_default_fields
      field_name_to_label[field[:name]] || field[:label]
    end

    def fetch_table_default_fields
      default_table_ui_columns.each { |c| c[:label] = fetch_field_label(c) }
    end

    def table_custom_fields
      custom_fields = []
      offb_form = Account.current.employee_offboarding_form
      return [] if offb_form.blank?
      active_actor_ids = offb_form.active_actor_ids
      active_actor_ids.each do |actor_id|
        actor_form = offb_form.actor_form(actor_id)
        next if actor_form.blank?
        actor_fields = actor_form.active_fields
        custom_fields.concat(exclude_custom_fields(actor_fields))
      end
      custom_fields
    end

    def table_nested_fields
      nested_fields_list = []
      table_custom_fields.each do |field|
        table_nested_fields_util(field, nested_fields_list)
      end
      nested_fields_list
    end

    def table_nested_fields_util(field, nested_fields_list)
      nested_fields = exclude_custom_fields(field.fields)
      return if nested_fields.blank?
      nested_fields.each do |nf|
        nested_fields_list << nf
        table_nested_fields_util(nf, nested_fields_list) if nf.fields.present?
      end
    end

    def failed_ids
      JSON.parse(params[:failed_ids])
    end

    def fetch_status_values
      Offboarding::Constants::STATUS.invert.map { |id, _val| {id: id, name: I18n.t("support.employee_offboarding.index.offboarding_ticket_status.#{Offboarding::Constants::STATUS_BY_KEY[id]}")} }
    end

    def require_feature
      return if Account.current.features_included?(:offboarding)
      render_request_error(:require_feature, 403, feature: 'employee_offboarding'.titleize)
    end
  end
end

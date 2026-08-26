# frozen_string_literal: true
module IntelligentAssignment
  module Policies
    class FilterComponentSourceData < Base
      include BusinessRules::FilterComponentHelper

      CONTACT_FIELDS = %w(location_id vip_user).freeze
      TICKET = 'ticket'
      REQUESTER = 'requester'

      attr_reader :item, :params, :modules, :account
      def initialize(item: nil, params:, options: {})
        @item = item
        @params = params
        @modules = params[:modules]
        @account = options.fetch(:account, ::Account.current)
        super(validator: options[:validator], delegator: options[:delegator])
      end

      def call
        return false if invalid_params?
        set_locale
        initialize_mod
        populate_response
      end

      private

      # need both agent and requester group
      def user_association_fields_hash(current_module, group_id_name, include_requester_groups: false)
        ordered_hash = {}
        ordered_hash['requester_group_ids'] = -> { requester_group_field_hash }
        ordered_hash['department_ids'] = -> { department_field_hash }
        ordered_hash
      end

      def requester_filter_fields
        Account.current.contact_form.contact_fields_from_cache.select do |field|
          field.name.in?(CONTACT_FIELDS)
        end
      end

      def get_requested_parent_catalog_category_choices
        categories = Workspace.current.catalog_categories
        translation_contexts = Catalog::Category.preload_category_translations(categories)
        categories.each_with_object({}) do |category, hash|
          hash[category.id.to_s] = category.translated_name(
            category_context: translation_contexts[category.workspace_id]
          )
        end
      end

      def populate_response
        @response = filter_component_source_data
        @response[0][:choices] += [approval_status_hash]
        @response
      end

      def should_render? # Override the method in filter component source data
        false
      end

      def should_render_requested_parent_fields(module_name)
        module_name == TICKET
      end

      def ignore_loading_field_choices?(field)
        false
      end

      def set_locale
        Helpdesk::Utils::LocaleMethods.set_locale
      end

      def initialize_mod
        @label_hash = modules.index_with { |mod| I18n.t("js_translations.intelligent_assignment_policies.filter_component.#{mod}") }
        @top_level_catalog_choices = account.service_catalog_enabled?
      end

      def nscname
        'intelligent_assignment_policy'
      end

      def action
        :filter_component_source_data
      end

      def load_basic_field_data(field, module_name, is_current_module_type_task)
        field_data = super
        if field.name == REQUESTER
          field_data[:name] = 'requester_id'
          field_data[:label] = I18n.t('custom_reports.ticket.filter.requester_id')
        end
        field_data[:name] = field.field_name if field.try(:multi_select_field?) || field.try(:all_lookup_field?)
        field_data
      end
    end
  end
end

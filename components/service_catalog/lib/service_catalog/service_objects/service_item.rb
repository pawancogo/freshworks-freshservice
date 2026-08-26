# frozen_string_literal: true
module ServiceCatalog
  module ServiceObjects
    class ServiceItem
      include ServiceCatalog::Helper::ServiceItemHelper
      include FormService::Attachment::Utils
      include FormService::Formula::Utils
      include FormService::Formula::ExpressionHelper

      def initialize(params)
        @params = params
        parse_sanitize unless @params['action'].to_sym == :destroy
      end

      def create_catalog_item
        @catalog_item = scoper.new(@params[:service_item])
        return handle_exception_message, false if !@catalog_item.save
        save_item
        return @catalog_item, true
      end

      def update_catalog_item(catalog_item)
        @catalog_item = catalog_item
        (return @catalog_item, true) if @catalog_item.update(@params[:service_item])
        return handle_exception_message, false
      end

      def destroy_catalog_item
        @catalog_item = scoper.find_by(display_id: @params[:id])
        (return nil, true) if @catalog_item.destroy
        return handle_exception_message, false
      end

      def self.fetch_catalog_items(service_form_ids, workspace_id = nil)
        scope = Workspace.current.catalog_items.active.where(service_form_id: service_form_ids)
        scope = scope.accessible_to_client(workspace_id) if workspace_id.present?
        scope.order(:name)
      end

      def self.paginated_service_items(params, applicable_to_workspace_id = nil)
        search_args = { workspace_id: params[:workspace_id] }
        page_no = (params[:page].to_i < 1) ? 1 : params[:page].to_i
        per_page = (params[:per_page].to_i < 1 || params[:per_page].to_i > 30) ? 30 : params[:per_page].to_i
        category = params[:category_id].present? ? Account.current.catalog_categories.find_by(id: params[:category_id]) : nil
        if params[:search_term].blank?
          base_scope = (category || Workspace.current).catalog_items.active
          base_scope = base_scope.accessible_to_client(applicable_to_workspace_id) if applicable_to_workspace_id.present?
          return base_scope.where(search_args).includes(:category).order(:name).paginate(page: page_no, per_page: per_page)
        end
        search_args[:applicable_to_workspace_id] = applicable_to_workspace_id if applicable_to_workspace_id.present?
        Catalog::Item.search_item(Account.current, category, params[:search_term], search_args, page_no, per_page, true)
      end

      private

      def save_item
        SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: @catalog_item.id, to_db: true})
      end

      def scoper
        Workspace.current.catalog_items.active
      end

      def parse_fields(field, parent_field = nil)
        field[:type] = ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[field[:field_type].to_sym]
        sanitize_attachment_types(field) if attachment_field?(field)
        if formula_field?(field)
          sanitize_help_text(field)
          convert_field_expr_to_evalserv(field) # Convert liquid format to evalserv format for storage
        end
        set_position(field[:choices]) if field[:choices].present? && !shared_field_referenced?(field)
        field['name'] = nil if field['id'].nil? && !shared_field_referenced?(field)
        field[:custom], field[:visible] = true unless field.key?(field[:custom]) && field.key?(field[:visible])
        if field['type'] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
          field['field_options']['content_name'] = RailsFullSanitizer.sanitize field['field_options']['content_name']
        else
          %w[label placeholder].each do |attribute|
            field[attribute] = RailsFullSanitizer.sanitize field[attribute]
          end
        end
        field['nodegroup_skip'] = field['field_options']['visible_in_portal']
      end

      def parse_sanitize
        ParamsHelper::assign_and_clean_params({ workspace_ids: :group_id}, @params[:agent_workspace_visibilities]) if @params[:agent_workspace_visibilities].present?
        @params[:service_item][:configs] = { attachment_mandatory: false, subject: 'Request for {{requested_for}}: {{item.name}}' }
        ParamsHelper::assign_and_clean_params({ custom_fields: :fields}, @params[:service_item])
        @params[:service_item][:fields].each do |field|
          parse_fields(field)
        end
        sanitize_formula_field_expressions(@params[:service_item][:fields])
      end

      def set_position(field_choices)
        field_choices.each_with_index do |f_d, i|
          f_d[:position] = i + 1
        end
      end

      def shared_fields_feature_enabled?
        ::Account.current.features_included?(::FeatureConstants::SERVICE_CATALOG)
      end

      def shared_field_referenced?(field)
        shared_fields_feature_enabled? && field.dig('reference', 'field_id') != nil
      end
    end
  end
end

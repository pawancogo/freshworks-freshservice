# frozen_string_literal: true
module Asset
  class ComponentsController < AssetsController
    before_action { !channel_api? }
    skip_before_action :check_params, :build_object
    before_action :load_asset
    before_action :load_object, only: [:update]
    before_action :sanitize_params, :validate_params

    def create
      create_helper(params[cname][:component_data])
    end

    def update
      update_helper(params[cname][:component_data])
    end

    private

    def create_helper(component_data)
      @component = @item.cmdb_components.build(component_type: component_type_id, data_set_attr: component_data)
      if @component.save
        render_view(Asset::ComponentBlueprint, @component, 200, {view: :public_api, root: :component})
      else
        render_custom_errors(@component)
      end
    end

    def update_helper(component_data)
      if @component.update(data_set_attr: component_data)
        render_view(Asset::ComponentBlueprint, @component, 200, {view: :public_api, root: :component})
      else
        render_custom_errors(@component)
      end
    end

    def load_asset
      @item = scoper.permissible(current_user).find_by(display_id: params[:api_asset_id])
      log_and_render_404 and return unless @item
      check_active_asset
    end

    def load_object
      @component = Cmdb::Component.find_by(id: params[:id], config_item_id: @item.id)
      log_and_render_404 and return unless @component
    end

    def validate_params
      @comp_filter = Asset::ComponentValidation.new(params[cname], @item, params[:action], @component)
      render_errors(@comp_filter.errors, @comp_filter.error_options) unless @comp_filter.valid?
    end

    def sanitize_params
      params[cname] = params.delete('asset')
      allowed_fields = create? ? Asset::AssetConstants::COMPONENT_FIELDS : :component_data
      params[cname].permit(allowed_fields)
    end

    def component_type_id
      Cmdb::Component::COMP_LABEL_BY_ID.invert[params[cname][:component_type]]
    end
  end
end

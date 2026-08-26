# frozen_string_literal: true
module Itil
  class ApiCabsController < ApiApplicationController
    before_action :delegator_validation, only: [:create, :update]

    def index
      super
      view = private_api? ? :private_api : :public_index
      render_data(blue_print.render_as_hash(@items, { view: view, root: :cabs }))
    end

    def show
      public_show
    end

    def create
      build_agent_groups_attributes if @add_members.present?
      if @item.save
        render_data(blue_print.render_as_hash(@item, { view: :public_show, root: :cab }))
      else
        render_custom_errors(@item)
      end
    end

    def update
      build_agent_groups_attributes if @add_members.present? || @remove_members.present?
      if @item.update(params[cname])
        render_data(blue_print.render_as_hash(@item, { view: :public_show, root: :cab }))
      else
        render_custom_errors(@item)
      end
    end

    private

    def public_show
      sideload_associations if @include_validation.include_array.present?
      render_data(blue_print.render_as_hash(@item, { view: :public_show, root: :cab, include: params[:include] }))
    end

    def load_objects
      @items = private_api? ? scoper : paginate_items(scoper)
    end

    def scoper
      current_account.cabs
    end

    def blue_print
      CabBlueprint
    end

    def feature_name
      :itil_modules
    end

    def sideload_associations
      @include_validation.include_array.each { |_association| increment_api_credit_by(1) }
    end

    def validate_url_params
      allowed_include = Itil::ApiCabConstants::ALLOWED_INCLUDE_PARAMS
      @include_validation = ApiIncludeValidation.new(params, allowed_include)
      render_errors @include_validation.errors, @include_validation.error_options unless @include_validation.valid?
    end

    def validate_params
      cab = ApiCabValidation.new(params[cname], @item)
      render_custom_errors cab, true unless cab.valid?
      @delegator_params = params[cname].slice(:add_members, :remove_members)
    end

    def sanitize_params
      @add_members = params[cname].delete(:add_members)
      @remove_members = params[cname].delete(:remove_members)
    end

    def delegator_validation
      cab_delegator = CabDelegator.new(@delegator_params)
      render_custom_errors(cab_delegator, true) unless cab_delegator.valid?
    end

    def build_agent_groups_attributes
      existing_agent_hash = @item.agent_groups.index_by(&:user_id)
      final_agent_list = []
      if @add_members.present?
        add_agent_list = @add_members.uniq - existing_agent_hash.keys
        final_agent_list |= add_agent_list.map { |agent_id| { user_id: agent_id } }
      end
      if @remove_members.present?
        remove_agent_list = @remove_members.uniq & existing_agent_hash.keys
        final_agent_list |= remove_agent_list.map { |agent_id| { id: existing_agent_hash[agent_id].id, _destroy: 1 } }
      end
      @item.agent_groups_attributes = final_agent_list
    end

    def accessible_permit_keys
      fields = Itil::ApiCabConstants.const_get("ALLOWED_#{action.upcase}_PARAMS")
      fields |= ['created_at'] if create? && partner_migration?
      fields
    end
  end
end

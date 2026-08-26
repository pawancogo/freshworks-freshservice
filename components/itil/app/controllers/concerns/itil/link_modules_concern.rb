# frozen_string_literal: true
module Itil
  module LinkModulesConcern
    extend ActiveSupport::Concern

    include ::Search::V2::AbstractController
    include DefaultLocaleConcern
    include Itil::ApiChildObjectHelper

    included do
      skip_before_action :initialize_search_parameters, :load_object, :after_load_object
      before_action :load_parent_meta, :load_parent_object, only: [:index, :associate, :destroy, :update]
      before_action :validate_filter_params, only: [:index]
      before_action :check_privilege
      before_action :validate_search_params, :initialize_search_parameters, only: :api_search
      before_action :validate_params, only: :associate
      before_action :validate_destroy_params, if: -> { validate_destroy_action? }
      before_action :delegator_validation, only: [:associate, :destroy]
    end

    def index
      load_objects
      render_response
    end

    def associate
      Itil::MultiAssociationService.call(
        base_item: @parent,
        associated_items: @link_module_delegator.send("#{cname}_ids"),
        associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[association_item_type],
        action: Itil::ApiItilConstants::LINK
      )
      return if cname_params['handle_partial_failure']
      load_associated_entities(conditions: { id: @link_module_delegator.send("#{cname}_ids") })
      render_associated_response
    end

    def destroy
      Itil::MultiAssociationService.call(
        base_item: @parent,
        associated_items: @link_module_delegator.send("#{cname}_id"),
        associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[association_item_type],
        action: Itil::ApiItilConstants::UNLINK
      )
      head :no_content
    end

    def api_search
      search_items
      render_view(blueprint, @items, :ok, { view: :api_association, root: cname.pluralize.to_sym })
    end

    private

    def search_items
      search(esv2_agent_models) do |results|
        @items = results
      end
    end

    def validate_params
      @link_module_validation = association_validation_class.new(params[cname])
      render_errors(@link_module_validation.errors, @link_module_validation.error_options) unless @link_module_validation.valid?(action)
    end

    def association_validation_class
      Itil::AssociationValidation
    end

    def delegator_validation
      @link_module_delegator = delegator_class.new(delegator_params, @parent)
      render_custom_errors(@link_module_delegator, true) unless @link_module_delegator.valid?(action)
    end

    def requester_sideload
      SideLoadOption.new(:requester, UserBlueprint, :summary, :requesters)
    end

    def delegator_params
      return delegator_destroy_params if destroy?
      params[cname]
    end

    def delegator_destroy_params
      { "#{cname}_display_id": params[:id] }
    end

    def render_response
      return render_associated_response unless filter_list?
      # unassociated list
      options = { view: filter_list_view, root: cname.pluralize.to_sym, unescape_html: true, meta: { has_next: response.headers['Link'].present? }}
      render_view(blueprint, @items, :ok, options)
    end

    def filter_list?
      @filter_list ||= filter_name.eql?(Itil::ApiItilConstants::LIST)
    end

    def filter_list_view
      :association_list
    end

    def filter_associated_view
      :api_association
    end

    def render_associated_response
      options = { view: filter_associated_view, root: cname.pluralize.to_sym, unescape_html: true }
      options[:meta] = { has_next: response.headers['Link'].present? } if index?
      @response_data = SideLoader.new(blueprint: blueprint, object: @items, blueprint_options: options, load_options: [requester_sideload]).render
      render '/response', status: :ok
    end

    def initialize_search_parameters
      super
      @klasses            = search_klasses
      @search_context     = search_context
      @no_render          = true
    end

    def validate_filter_params
      params.permit(allowed_filter_params)
      @filter = association_filter_validation_class.new(params, nil, true)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
    end

    def association_filter_validation_class
      Itil::AssociationFilterValidation
    end

    def validate_search_params
      params.permit(search_permit_params)
    end

    def search_permit_params
      Itil::ApiItilConstants::SEARCH_FIELDS
    end

    def allowed_filter_params
      ApiConstants::DEFAULT_INDEX_FIELDS | [@parent_attr.to_s, Itil::ApiChildObjectConstants::TYPE, Itil::ApiChildObjectConstants::FILTER]
    end

    def filter_name
      filter_value = params[Itil::ApiChildObjectConstants::FILTER]
      @filter_name ||= filter_value.nil? ? Itil::ApiItilConstants::ASSOCIATED : filter_value
    end

    def association_item_type
      cname.to_sym
    end

    def validate_destroy_action?
      false
    end

    def feature_name
      :itil_modules
    end
  end
end

# frozen_string_literal: true

module Entity
  class EntitiesController < ApplicationController
    before_action :validate_params, only: %i[create update]
    before_action :load_object, only: %i[show update destroy]
    before_action :restrict_destroy_primary_entity, only: :destroy
    before_action :validate_filter_params, :load_objects, only: %i[index]
    before_action :delegator_validation, only: %i[create update]
    before_action :build_object, only: %i[create]

    def index
      options = { view: :index, root: :entities, meta: ListMetaBuilder.new(@items).as_json }
      render_view(blueprint, @items, :ok, options)
    end

    def show
      render_view(blueprint, @item, :ok, { view: :details, root: :entity })
    end

    def create
      if @item&.persisted? && @item.errors.empty?
        render_view(blueprint, @item, :created, { view: :details, root: :entity })
      else
        render_custom_errors(@item)
      end
    end

    def update
      @item = ::ServiceObjects::Entity::EntityUpdate.call(
        entity: @item,
        entity_params: params[cname]
      )
      if @item&.errors&.any?
        render_custom_errors(@item)
      else
        render_view(blueprint, @item, :ok, { view: :details, root: :entity })
      end
    end

    def destroy
      @item = ::ServiceObjects::Entity::EntityUpdate.call(
        entity: @item,
        entity_params: { status: :deleted }
      )
      render_custom_errors(@item) and return if @item&.errors&.any?

      head :accepted
    end

    private

    def load_object(_items = scoper)
      @item = scoper.find_by(display_id: params[:id])
      log_and_render_404 unless @item
    end

    def restrict_destroy_primary_entity
      return if @item.blank?
      return unless @item.primary_entity?

      render_request_error(:cannot_delete_primary_entity, :unprocessable_entity)
    end

    def load_objects
      @items = scoper.paginate(page: page, per_page: per_page)
      @items = @items.where(status: params[:status]) if params[:status].present?
    end

    def scoper
      current_account.entities.includes(:workspace_entities).visible
    end

    def blueprint
      EntityBlueprint
    end

    def build_object
      @item = ::ServiceObjects::Entity::EntityCreate.call(entity_params: params[cname])
    end

    def permit_params
      logo_permit = ParamsHelper.hash_like?(params.dig(cname, :entity_logo)) ? Constants::ENTITY_LOGO_HASH : Constants::ENTITY_LOGO
      base_permit = [:name, :description, :status, :language, :timezone, workspace_ids: [], email_domains: []]
      params[cname] = params[cname].permit(*base_permit, *logo_permit)
    end

    def validate_filter_params
      params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, *Constants::INDEX_FIELDS)
      filter_validation = EntityFilterValidation.new(params)
      render_errors(filter_validation.errors, filter_validation.error_options) unless filter_validation.valid?
    end

    def validate_params
      validation = EntityValidation.new(params[cname], action_name)
      render_custom_errors(validation, true) unless validation.valid?
    end

    def delegator_validation
      delegator = EntityDelegator.new(params[cname], action_name, @item)
      render_custom_errors(delegator, true) unless delegator.valid?
    end
  end
end

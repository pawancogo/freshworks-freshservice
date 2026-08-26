# frozen_string_literal: true
module Itil
  module ApiPlanningFieldsConcern
    extend ActiveSupport::Concern

    included do
      include Itil::ApiChildObjectHelper
      include EmberCloudFilesHelper

      skip_before_action :before_load_object, :load_object, :after_load_object, :before_build_object, :build_object
      before_action :load_parent_meta, :load_parent_object
      before_action :check_privilege
      before_action :validate_filter_params, only: :index
      before_action :validate_planning_type, except: :index
      before_action :permit_params, only: [:create, :update]
      before_action :delegator_validation, except: :index
      before_action :validate_params, :sanitize_params, only: [:create, :update]
    end

    def index
      render_view(blueprint, @parent.planning_fields_for_api.compact, :ok, { view: :private_planning_field, root: "#{response_root_key}_planning_fields" })
    end

    def create
      assign_protected
      render_response(:created) and return if @item.save
      render_custom_errors
    end

    def update
      super
      return if performed?
      render_response
    end

    def destroy
      head :no_content and return if @item.destroy
      render_custom_errors
    end

    private

    def assign_protected
      @item.account_id ||= current_account.id
      @item.user_id ||= current_user.id # if @item.respond_to?(:user_id) will be needed for other modules.
      @item.description_html = params[cname]['description_html'] if create?
      associate_attachments(@attachments) if @attachments
    end

    def render_response(status = :ok)
      render_view(blueprint, @item, status, { view: blue_print_view_name, root: response_root_key_name })
    end

    def blue_print_view_name
      :private_planning_field
    end

    def response_root_key_name
      "#{response_root_key}_planning_field".to_sym
    end

    def root_key
      @root_key ||= @parent_association.singularize.to_sym
    end

    def blueprint
      Itil::PlanningBlueprint
    end

    def validate_filter_params(additional_fields = [@parent_attr.to_s, 'type'])
      super
    end

    def validate_planning_type
      validate_required_params
      @planning_type = params['id']
      render_errors({ id: I18n.t('validation.invalid_value') }, { code: :invalid_value }) and return if invalid_planning_type
    end

    def accessible_permit_keys
      Itil::ApiChildObjectConstants::Planning::UPDATE_FIELDS
    end

    def validate_params
      @api_validation = Itil::ApiPlanningFieldsValidation.new(params[cname], @item)
      render_custom_errors(@api_validation, true) unless @api_validation.valid?(action)
    end

    def sanitize_params
      ParamsHelper.assign_and_clean_params({ description: :description_html }, params[cname])
      @attachments = params[cname].delete(Itil::ApiChildObjectConstants::Planning::ATTACHMENT)
    end

    def delegator_validation
      @planning_field_delegator = delegator_class.new(@parent, delegator_params)
      render_errors(@planning_field_delegator.errors, @planning_field_delegator.error_options) and return unless @planning_field_delegator.valid?(action)
      @item = @planning_field_delegator.item
    end

    def delegator_params
      { type: @planning_type.dup }
    end

    def delegator_class
      Itil::ApiPlanningFieldsDelegator
    end

    def validate_required_params
      keys = update? ? update_required_params : ['id'].freeze
      params.require(keys)
    end

    def update_required_params
      Itil::ApiChildObjectConstants::Planning::REQUIRED_PARAMS + [@parent_attr, cname.to_sym].freeze
    end

    def invalid_planning_type
      return Itil::ChangeConstants.analysis_names_keys.exclude?(@planning_type) if root_key.eql?(:itil_change)
      Itil::ApiChildObjectConstants::Planning::TYPES_MAPPING[root_key].exclude?(@planning_type.to_sym)
    end

    def feature_name
      :itil_modules
    end

    def response_root_key
      @parent.class.name.demodulize.downcase
    end
  end
end

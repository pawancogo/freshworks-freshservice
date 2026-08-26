# frozen_string_literal: true
module Sla
  module Api
    class SlaPoliciesController < ApiApplicationController
      include ReorderUtilityConcern
      include Helpdesk::Utils::LocaleMethods
      include BusinessRules::FilterComponentHelper

      before_action :set_locale, only: [:filter_component_source_data]
      before_action :initialize_mod, only: [:filter_component_source_data]
      before_action :load_meta_data, only: [:show]
      before_action :validate_object, only: [:create, :update]

      skip_before_action :load_object, only: [:reorder, :filter_component_source_data]

      around_replica_for(actions: %i[index show filter_component_source_data])

      def index
        render_sla_policy(200, scoper, :basic)
      end

      def destroy
        @item.soft_delete
        head :no_content
      rescue
        render_custom_errors
      end

      def create
        @item.save ? render_sla_policy(201) : render_custom_errors
      end

      def show
        render_sla_policy(200, @item, :private_api, @meta_data)
      end

      def update
        @item.save ? render_sla_policy : render_custom_errors
      end

      private

      def render_sla_policy(status = 200, item = @item, view = :private_api, options = {})
        render_view(SlaPolicyBlueprint, item, status, { view: view, root: root_name }.merge(options))
      end

      def scoper
        Workspace.current.safe_send(scope_name).safe_send(parent_entity).all_policies
      end

      def reorder_scoper
        scoper
      end

      # if we're moving slas to cache, need to clear cache once reorder is done.

      def scope_name
        index? ? :sla_policies : :ws_sla_policies
      end

      def validate_params
        validation = Sla::PolicyValidation.new(params.to_h)
        render_custom_errors(validation, true) if validation.invalid?
      end

      def sanitize_params
        # make resolution agents_id and ag_list unique
        (params[cname][:escalations]&.[](:resolution) || {}).each do |_level, escalation_data|
          escalation_data[:agents_id].uniq! if escalation_data[:agents_id].present?
          escalation_data[:ag_list].uniq! if escalation_data[:ag_list].present?
        end
      end

      def accessible_permit_keys
        PolicyConstants::SLA_ACCESSIBLE_FIELDS
      end

      def validate_object
        @item.assign_attributes(params[cname]) if update?

        delegator = Sla::PolicyDelegator.new(@item, { scoper: scoper, mod: parent_entity })
        render_errors(delegator.errors, delegator.error_options) unless delegator.valid?(action)
      end

      def get_fields_by_module(module_name)
        Workspace.current.safe_send("#{module_name}_fields_from_cache") # need to change when ticket is moved to this controller.
      end

      def fetch_meta_fields
        super.push('owner_id')
      end

      def load_meta_data
        super
        @meta_data[:meta] = {} if @meta_data[:meta].blank?
        @meta_data[:meta][:escalations_data] = load_escalations_meta
      end

      # this meta returns agent name and group name to render it in the UI - show action.
      def load_escalations_meta
        return {} if @item.escalations.try(:[], :resolution).blank?
        {}.tap do |h|
          agent_ids = @item.escalations[:resolution].values.map { |v| v[:agents_id] }.flatten.uniq - BaseLevelAgreement::USER_PLACE_HOLDER.values
          group_ids = @item.escalations[:resolution].values.map { |v| v[:ag_list] }.flatten.uniq
          h[:agents] = agents_name_by_id(agent_ids) if agent_ids.present?
          h[:groups] = groups_name_by_id(group_ids) if group_ids.present?
        end
      end

      def agents_name_by_id(agent_ids)
        current_account.agents_details_from_cache.select { |i| agent_ids.include?(i.id) }.map { |u| [u.id, u.name] }.to_h
      end

      def groups_name_by_id(group_ids)
        current_account.groups_from_cache.select { |i| group_ids.include?(i.id) }.map { |u| [u.id, u.name] }.to_h
      end

      def initialize_mod
        @modules = params[:modules]
        @label_hash = {}
        @modules.each { |mod| @label_hash[mod] = I18n.t("itil.field_template.#{mod}_fields") }
      end

      def root_name
        index? ? controller_name : cname
      end

      def validate_filter_params
        additional_params = [:parent_entity, :workspace_id]
        super(additional_params)
      end

      def admin_module
        true
      end

      def feature_name
        [:customer_slas, :itil_modules]
      end

      def self.wrap_params
        [:sla_policy, exclude: [], format: [:json]]
      end

      def permit_fields # for reorder utility.
        [:parent_entity, reorderlist: {}]
      end

      def parent_entity
        @_parent_entity ||= params.delete(:parent_entity).to_sym
      end

      wrap_parameters(*wrap_params)
    end
  end
end

# frozen_string_literal: true

module Ticket
  class ChangesController < Ticket::ApplicationController
    include Ticket::ChangeConstants
    include DefaultLocaleConcern
    include Ticket::ItilCommonMethods
    include Ticket::AssociationCommonMethods

    skip_before_action :load_object
    before_action :load_ticket, only: [:index, :update, :associate]
    before_action :verify_permission, only: [:index, :update, :associate]
    before_action :check_user_privilege, only: [:update , :associate ]
    before_action :validate_params, only: [:update, :associate]
    before_action :delegator_validation, only: [:update, :associate]

    def index
      super
      build_index_response
      render '/response', status: :ok
    end

    def update
      if params[:type].eql?(LINK)
        link_change
        render_associated_response(@ticket_delegator.change_ids)
      else
        unlink_change
        head :ok
      end
    end

    def associate
      link_change
      render_associated_response(@ticket_delegator.change_ids)
    end

    private

    def load_associated_items(item_ids: nil)
      # multi_association_erm_flag cleanup revisit
      item_ids = params[:change_type].eql?(CHANGE_TYPE) ? @ticket.changes_attribute_for_getter : @ticket.change_causes_attribute_for_getter if index?
      @items = Account.current.itil_changes.where(id: item_ids) if item_ids
    end

    def load_all_items
      @items = current_account.itil_changes.permissible(api_current_user).latest.exclude(exclude_associated_changes_id).includes(:itil_module_status)
    end

    def exclude_associated_changes_id
      return Helpdesk::Ticket.changes_for_incident(@ticket.id).ids
    end

    def validate_filter_params
      params.permit(*CHANGE_INDEX_FIELDS)
      validation_caller
      @filter = Itil::AssociationFilterValidation.new(params, nil, true)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
    end

    def validate_params
      params.permit(*CHANGE_UPDATE_FIELDS)
      validation_caller
    end

    def validation_caller
      validation = Ticket::ChangeValidation.new(params, nil, true)
      render_errors(validation.errors, validation.error_options) unless validation.valid?
    end

    def link_change
      Itil::MultiAssociationService.call(base_item: @ticket, associated_items: @ticket_delegator.change_ids, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[params[:change_type].singularize.to_sym], action: :link)
    end

    def unlink_change
      Itil::MultiAssociationService.call(base_item: @ticket, associated_items: @ticket_delegator.change_ids, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[params[:change_type].singularize.to_sym], action: :unlink)
    end

    def delegator_validation
      type = params[:type].presence || ( current_action?('associate') ? :link : :unlink )
      @ticket_delegator = Ticket::ChangeDelegator.new(@ticket, { change_type: params[:change_type], change_display_ids: params[:id] || params[:item_ids], type: type })
      render_errors(@ticket_delegator.errors, @ticket_delegator.error_options) and return unless @ticket_delegator.valid?
    end

    def build_index_response
      return super unless filter_list?
      options = { view: :association_list, root: cname.pluralize.to_sym, unescape_html: true, meta: { has_next: response.headers['Link'].present? }}
      @response_data = blueprint.render_as_hash(@items, options)
    end

    def blueprint
      Change::ChangeBlueprint
    end

    def root
      :changes
    end

    def user_privilege
      :view_changes
    end
  end
end

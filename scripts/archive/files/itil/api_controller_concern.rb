# frozen_string_literal: true

module Itil::ApiControllerConcern
  extend ActiveSupport::Concern

  included do
    include Itil::ApiControllerMethods
    include CloudFilesHelper
    include Conversations::Email
    include Itil::EmailCommands
    include Itil::TableViewMethods
    include Itil::FreezeChangePlanning
    include Itil::ItilFilterControllerMethods
    include PersonalisedColumnsViewConcern
    include QuickUpdatesConcern
    include Helpdesk::Utils::LocaleMethods
    include TpcrHelperMethods

    around_replica_for(actions: %i[index show])
    before_action :load_parent_meta, except: [:form_fields, :api_form_fields]
    before_action :set_locale, if: :set_locale_methods
    before_action :load_cached_filters, :load_filter, only: :filtered_index, unless: :custom_search?
    before_action :cache_filter_params, :set_default_filter, only: [:filtered_index], if: :custom_search?
    before_action :load_personalised_columns, :validate_sync, only: :filtered_index
    before_action :sanitize_view_pref_params, only: [:set_view_preference]
    before_action :load_object, except: Itil::ApiItilConstants::ITIL_LOAD_OBJECT_EXCEPT
    before_action :after_load_object, except: Itil::ApiItilConstants::ITIL_AFTER_LOAD_OBJECT_EXCEPT
    before_action :sanitize_params, :validate_params, :sanitize_checkbox_values, only: [:create, :update]
    before_action :build_object, only: :create
    before_action :required_plan_end_cal, :build_body_attributes, only: [:create, :update]
    before_action :validate_filter_params , only: :index
    before_action :validate_url_params, only: :show
    before_action :map_values_to_ids, only: [:create, :update]
    before_action :assign_protected, only: [:create]
  end

  private

  def custom_search?
    (!params[:list_headers] || params[:unsaved_view])
  end

  def set_locale_methods
    [:fetch_drop_down_values, :fetch_change_status_values, :filtered_index].include?(params[:action].to_sym) ||
      ([:api_form_fields, :form_fields].include?(params[:action].to_sym) && private_api? && params[:type].eql?('change'))
  end
end

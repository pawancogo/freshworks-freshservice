# frozen_string_literal: true
class Itil::FormFieldsController < ApplicationController
  helper Itil::FieldTemplatesHelper
  helper Itil::TaskFormulaPlaceholdersHelper
  include Itil::FieldTemplateHelperMethods
  include Itil::RouteHelper

  before_action :validate_feature, :set_selected_tab, :set_current_workspace
  verify_workspace_access! mod: :ticket_fields, if: -> { %i[ticket].include?(params['module_name'].to_sym) }
  before_action :render_404, unless: :ws_feature_check?
  before_action :form_fields

  def index
    render 'form_fields', locals: { mod: params[:module_name] }
  end

  protected

  def set_selected_tab
    @selected_tab = :admin
  end

  def validate_feature
    redirect_to resource_locator('field_templates', :index) and return unless CommonConstants::SCOPE_MODULES.include?(params[:module_name].to_sym)
    requires_feature(:itil_modules) if CommonConstants::ITIL_MODULES.include?(params[:module_name].to_sym)
  end

  def ws_feature_check?
    return true unless CommonConstants::ITIL_MODULES.include?(params[:module_name].to_sym)
    Workspace.current.itil_enabled?
  end
end

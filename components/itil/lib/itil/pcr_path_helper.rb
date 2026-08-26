# frozen_string_literal: true
module Itil::PcrPathHelper
  extend self

  def ember_path(mod, params)
    action_name = params[:action].to_sym
    if action_name == :show
      "#{ember_list_path(mod)}/#{params[:id]}"
    elsif action_name == :index
      ember_list_path(mod)
    elsif action_name == :new
      ember_new_path(mod)
    end
  end

  def ember_enabled?(mod)
    true
  end

  private

  def ember_list_path(mod)
    Ember::PathConstants.const_get("#{mod.pluralize.upcase}_LIST_PATH")
  end

  def ember_new_path(mod)
    Ember::PathConstants.const_get("NEW_#{mod.upcase}_PATH")
  end
end

# frozen_string_literal: true
module EmberValidation
  extend ActiveSupport::Concern

  included do
    before_action :module_access_allowed?, if: -> { check_print_action? }
  end

  def check_print_action?
    params[:rest] =~ %r{^[a-z]+/\d+/print$} && mod_type.in?(%w[tickets changes])
  end

  def module_access_allowed?
    mod = mod_type.singularize
    permission = current_user.safe_send("has_#{mod}_permission?", load_mod_object)
    access_denied unless permission
  end

  def mod_type
    params[:rest].split('/').first
  end

  def load_mod_object
    mod_id = params[:rest].split('/').second
    (mod_type == 'tickets') ? Account.current.tickets.find_by(display_id: mod_id) : Account.current.itil_changes.find_by(display_id: mod_id)
  end

  def redirect_path
    Ember::PathConstants.const_get("#{mod_type.upcase}_LIST_PATH")
  end

  def access_denied
    flash[:error] = t('flash.general.access_denied')
    redirect_to redirect_path
  end
end

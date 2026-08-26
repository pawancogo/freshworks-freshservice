# frozen_string_literal: true

class Portal::PreviewRedirect
  URL_HELPER = Rails.application.routes.url_helpers
  def initialize(page_label:)
    @page_label = page_label.to_s
    @current_user = User.current
    @current_account = Account.current
  end

  def call
    "#{url}?preview=true"
  end

  private

  def url
    show_page? ? show_page_path : index_page_path
  rescue
    URL_HELPER.support_home_path
  end

  def show_page?
    page_model_action.present?
  end

  def show_page_path
    URL_HELPER.send(path_method_name, id: scoped_id)
  end

  def index_page_path
    URL_HELPER.send(path_method_name)
  end

  def path_method_name
    Portal::Page.page_redirects[@page_label]
  end

  def page_model_action
    @_page_model_action ||= Portal::Page.page_model_action[@page_label]
  end

  def scoped_id
    @page_label.eql?('ticket_view') ? user_scoped_id : account_scoped_id
  end

  def user_scoped_id
    module_item = @current_user.send(page_model_action).visible.first if @current_user.respond_to?(page_model_action)
    module_item.display_id if module_item.present?
  end

  def account_scoped_id
    module_item = @current_account.send(page_model_action).first if @current_account.respond_to?(page_model_action)
    module_item.id if module_item.present?
  end
end

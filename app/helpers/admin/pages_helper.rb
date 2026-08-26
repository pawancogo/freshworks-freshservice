# frozen_string_literal: true

module Admin::PagesHelper
  private

  def code_editor_options
    form_options = { 'height' => '400px', 'data-fullscreen-title' => fullscreen_title,
                     'data-fullscreen-actions' => '#page_btns .portal-form-actions' }
    form_options.merge!(mode: 'htmlmixed', class: 'hbstemplate') if current_account.support_v2_enabled?
    form_options
  end

  def fullscreen_title
    "<span class='light'>#{editor_title}</span>"
  end

  def editor_title
    t('rebranding_portal.editing', page: t("portal_pages.pages.#{@portal_page.token}"))
  end
end

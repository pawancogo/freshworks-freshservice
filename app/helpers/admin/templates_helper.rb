# frozen_string_literal: true

module Admin::TemplatesHelper
  # Form builder used for including code_editor helper
  include FormBuilders
  # ActionView::Base.default_form_builder = FormBuilders::CodeMirrorBuilder
  FULLSCREEN_TITLE_MAP = { head: "portalcss.layout_pages.head_layout_title",
                           header: "portalcss.layout_pages.header_layout_title",
                           footer: "portalcss.layout_pages.footer_layout_title",
                           layout: "portalcss.layout_pages.pagelayout_title" }

  PREFERENCE_GROUPS = { background: { v1: [:bg_color, :header_color, :footer_color, :help_center_color],
                                      v2: [:bg_color, :header_color, :footer_color] },
                       nav: { v2: [:nav_background, :nav_active, :nav_hover] },
                       tab: { v1: [:tab_color, :tab_hover_color] },
                       font: { v1: [:baseFont, :textColor, :headingsFont, :headingsColor],
                               v2: [:baseFont, :textColor, :headingsFont, :headingsColor,
                                    :secondaryFont, :secondaryColor] },
                       link: { v1: [:linkColor, :linkColorHover],
                               v2: [:linkColor, :linkColorHover] },
                       button: { v1: [:inputFocusRingColor, :btn_primary_background, :btn_background],
                                 v2: [:inputFocusRingColor, :btn_primary_background, :btn_background] } }.deep_freeze

  def preference_groups(preference)
    PREFERENCE_GROUPS[preference][current_account.portal_version]
  end

  def fullscreen_title(title)
    "<span class='light'>#{t("portalcss.editing")}</span> : #{t(title)}"
  end

  def portal_name
    @portal.name
  end

  def get_page_id(page)
    page_keys[page]
  end

  def api_v1_allowed_account?
    current_account.api_v1_deprecated_pc_feature? && !current_account.api_v1_restricted?
  end

  def api_v1_deprecated_account?
    current_account.api_v1_restricted? && current_account.deprecate_api_v1?
  end
  def portals_back_text
    current_account.mee_multiple_portals_erm? ? support_portal_text : I18n.t('admin.home.index.rebranding')
  end
  def support_portal_text
    old_or_new_msp ? I18n.t('admin.home.index.multi-portals') : I18n.t('admin.home.index.portal')
  end
  def old_or_new_msp
    current_account.msp_enabled? || current_account.features_included?(:multiple_portals)
  end

  private

  def code_editor_options(field)
    default_code_editor_options.merge('data-fullscreen-title' => fullscreen_title(FULLSCREEN_TITLE_MAP[field]))
  end

  def default_code_editor_options
    @_default_code_editor_options ||= begin
      default_options = { :height => "150px", "data-fullscreen-actions" => "#layout_btns .portal-form-actions" }
      default_options['class'] = 'hbstemplate' if current_account.support_v2_enabled?
      default_options
    end
  end

  def page_keys
    @_page_keys ||= Portal::Page.page_key_by_token
  end
end

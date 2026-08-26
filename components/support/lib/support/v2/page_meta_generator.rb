# frozen_string_literal: true

module Support::V2::PageMetaGenerator
  private

  PAGE_META_MAP = {
    'support/v2/home' => {
      index: {
        token: :portal_home
      }
    },
    'support/v2/tickets' => {
      show: {
        token: :ticket_view,
        page_title: -> (controller) {
          ticket = controller.send(:ticket)
          "[##{ticket.display_id}] #{ticket.subject}"
        }
      },
      index: {
        token: :ticket_list
      },
      new: {
        token: :submit_ticket
      }
    },
    'support/v2/catalog/items' => {
      show: {
        token: :catalog_item
      },
      index: {
        token: :catalog_items
      }
    },
    'support/v2/solutions' => {
      index: {
        token: :solution_home
      },
      show: {
        token: :solution_category,
        page_title: -> (controller) { controller.send(:category).name }
      }
    },
    'support/v2/solutions/folders' => {
      show: {
        token: :article_list,
        page_title: -> (controller) { controller.send(:folder).name }
      }
    },
    'support/v2/solutions/articles' => {
      show: {
        token: :article_view,
        page_title: -> (controller) { controller.send(:article).title }
      }
    },
    'support/v2/announcements' => {
      show: {
        token: :portal_home
      },
      index: {
        token: :portal_home
      }
    },
    'support/v2/profiles' => {
      edit: {
        token: :profile_edit
      },
      update: {
        token: :profile_edit
      }
    },
    'support/v2/approvals' => {
      pending: {
        token: :pending_approvals
      }
    },
    'support/search_v2/suggest' => {
      all: {
        token: :search
      }
    },
    'support/search_v2/spotlight' => {
      solutions: {
        token: :search
      },
      tickets: {
        token: :search
      },
      changes: {
        token: :search
      },
      catalog_items: {
        token: :search
      }
    },
    'support/signups' => {
      new: {
        token: :user_signup
      },
      create: {
        token: :user_signup
      }
    },
    'password_resets' => {
      edit: {
        token: :password_reset
      },
      update: {
        token: :password_reset
      }
    },
    'support/login' => {
      new: {
        token: :user_login
      },
      create: {
        token: :user_login
      }
    },
    'support/changes' => {
      index: {
        token: :change_list
      }
    }
  }

  def current_page_token
    @current_page_token ||= PAGE_META_MAP.dig(controller_path, action, :token) || :portal_home
  end

  def page_title(status)
    @page_title ||= error_title(status) || dynamic_page_title || I18n.t("portal_meta.titles.#{current_page_token}") || I18n.t('support_title')
  end

  def dynamic_page_title
    return unless PAGE_META_MAP.dig(controller_path, action, :page_title)
    PAGE_META_MAP[controller_path][action][:page_title].call(self)
  end

  def error_title(status)
    ::SupportV2Response::ERROR_MESSAGE[status] if Rack::Utils.status_code(status) > 400
  end
end

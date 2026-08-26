# frozen_string_literal: true

module PortalCustomization
  class LegacyContentDownload
    DEFAULT_PAGES = {
      v1: {
        portal_home: "components/support/app/views/support/home/index.portal",
        user_signup: "components/support/app/views/support/signups/new.portal",
        search: "components/support/app/views/support/search/show.portal",
        solution_home: "components/support/app/views/support/solutions/index.portal",
        solution_category: "components/support/app/views/support/solutions/show.portal",
        article_list: "components/support/app/views/support/solutions/folders/show.portal",
        article_view: "components/support/app/views/support/solutions/articles/show.portal",
        announcements_home: "components/support/app/views/support/announcements/index.portal",
        announcement_view: "components/support/app/views/support/announcements/show.portal",
        pending_approvals: "components/support/app/views/support/approvals/pending.portal",
        submit_ticket: "components/support/app/views/support/tickets/new.portal",
        ticket_list: "components/support/app/views/support/tickets/index.portal",
        ticket_view: "components/support/app/views/support/tickets/show.portal"
      },
      v2: {
        portal_home: "public/hbs-templates/support_v2/pages/home.hbs",
        user_signup: "public/hbs-templates/support_v2/pages/signup.hbs",
        user_login: "public/hbs-templates/support_v2/pages/login.hbs",
        search_layout: "public/hbs-templates/support_v2/pages/search.hbs",
        search_result: "public/hbs-templates/support_v2/pages/search_results.hbs",
        solution_home: "public/hbs-templates/support_v2/pages/solutions_home.hbs",
        solution_category: "public/hbs-templates/support_v2/pages/solutions_folder_list.hbs",
        article_list: "public/hbs-templates/support_v2/pages/articles_list.hbs",
        article_view: "public/hbs-templates/support_v2/pages/article_view.hbs",
        announcements_home: "public/hbs-templates/support_v2/pages/announcements_list.hbs",
        announcement_view: "public/hbs-templates/support_v2/pages/announcement_detail.hbs",
        pending_approvals: "public/hbs-templates/support_v2/pages/approval_list.hbs",
        submit_ticket: "public/hbs-templates/support_v2/pages/ticket_new.hbs",
        ticket_list: "public/hbs-templates/support_v2/pages/ticket_list.hbs",
        ticket_view: "public/hbs-templates/support_v2/pages/ticket_show.hbs"
      }
    }.freeze

    DEFAULT_LAYOUT = {
      v1: {
        header: "app/views/portal/_header.portal",
        footer: "app/views/portal/_footer.portal",
        layout: "app/views/portal/_layout.portal",
        head: "app/views/portal/_head.portal"
      },
      v2: {
        header: "public/hbs-templates/support_v2/layout/header.hbs",
        footer: "public/hbs-templates/support_v2/layout/footer.hbs",
        layout: "public/hbs-templates/support_v2/layout/page_layout.hbs",
        head: "app/views/layouts/support_v2/head.html"
      }
    }.freeze

    def initialize(portal:)
      @portal = portal
      @zip_generator = ZipGenerator.new
    end

    def call
      customized_portal_template.each_key { |files| add_nested_files_in_zip(files) }
      @zip_generator.generate_zip
    end

    private

    def version
      @_version ||= Account.current.support_v2_enabled? ? :v2 : :v1
    end

    def customized_portal_template
      @_customized_portal_template ||= default_portal_template.deep_merge(customized_template_from_portal)
    end

    def default_portal_template
      {
        pages: default_pages,
        template: default_template
      }.with_indifferent_access
    end

    def default_template
      {
        preferences: Portal::Template::DEFAULT_PREFERENCES[version],
        custom_css: ''
      }.merge(default_layout)
    end

    def default_pages
      DEFAULT_PAGES[version].transform_values { |filepath| File.read(filepath) }
    end

    def default_layout
      DEFAULT_LAYOUT[version].transform_values { |filepath| File.read(filepath) }
    end

    def customized_template_from_portal
      {
        pages: customized_pages,
        template: customized_layout
      }.with_indifferent_access
    end

    def customized_layout
      default_portal_template[:template].keys.index_with do |key|
        @portal.template.send(key)
      end.compact
    end

    def customized_pages
      @portal.template.pages.map { |page| [Portal::Page.page_token_by_key[page.page_type], page.content] }.to_h
    end

    def add_nested_files_in_zip(files)
      customized_portal_template[files].each do |file_name, file_content|
        @zip_generator.add_file(file_name, file_content)
      end
    end
  end
end

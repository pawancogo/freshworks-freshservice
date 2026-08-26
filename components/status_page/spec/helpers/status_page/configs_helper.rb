# frozen_string_literal: true

module StatusPage
  module ConfigsHelper
    def empty_status_page_config(empty_data: false)
      Config.clear_cache_for(:status_page)
      return Config.status_page(Workspace.current) if Config.status_page(Workspace.current)
      Config.status_page = {
        account_id: rand(1..100),
        status_pages: empty_data ? [] : [{}],
        workspace: status_page_workspace,
      }
      Config.status_page(status_page_workspace)
    end

    def save_single_status_page_config(custom_domain: nil)
      Config.clear_cache_for(:status_page)
      return Config.status_page(Workspace.current) if Config.status_page(Workspace.current)
      Config.status_page = {
        account_id: rand(1..100),
        status_pages: [
          {
            id: rand(1..100),
            name: Faker::Lorem.word,
            custom_domain: custom_domain,
            domain: "#{Faker::Internet.domain_word}.status.fs.com"
          }
        ],
        workspace: status_page_workspace,
      }
      Config.status_page(status_page_workspace)
    end

    def save_status_page_config(count: 1)
      Config.clear_cache_for(:status_page)
      return Config.status_page(Workspace.current) if Config.status_page(Workspace.current)
      Config.status_page = {
        account_id: rand(1..100),
        status_pages: build_status_pages(count),
        workspace: status_page_workspace,
      }
      Config.status_page(status_page_workspace)
    end

    private

    def status_page_workspace
      return Workspace.current if Workspace.current.is_a?(Workspace)

      @status_page_workspace ||= Workspace.new(display_id: FactoryBot.generate(:workspace_helper_display_id)).make_current
    end

    def build_status_pages(count)
      # IDs must be unique: channel APIs find/delete a single hash; duplicate ids leave a sibling
      # entry in config and make destroy specs flaky.
      base_id = rand(1..900_000)
      Array.new(count) do |i|
        {
          id: base_id + i,
          name: Faker::Lorem.word,
          custom_domain: "#{Faker::Internet.domain_word}.#{Faker::Internet.domain_name}",
          domain: "#{Faker::Internet.domain_word}.status.fs.com"
        }
      end
    end
  end
end

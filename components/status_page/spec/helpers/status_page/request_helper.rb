# frozen_string_literal: true

module StatusPage
  module RequestHelper
    def status_page_response_data
      OpenStruct.new.tap do |hash|
        hash.body = {
          status_page: {
            id: rand(1..10),
            name: Faker::Lorem.word,
            domain: random_domain,
            account: {
              id: rand(1..10),
              product_name: Faker::Lorem.word,
              product_subdomain: random_domain,
              state: rand(0..2)
            }
          }
        }.to_json
      end
    end

    def status_page_request_body(workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      {
        status_page: {
          name: Faker::Lorem.word,
          domain: "#{Faker::Internet.domain_word}.status.freshgenie.com"
        },
        workspace_id: workspace_id
      }
    end

    def build_exception(code, body = '')
      error = OpenStruct.new
      error.code = code
      error.body = body
      error
    end

    private

    def random_domain
      "#{Faker::Internet.domain_word}.#{Faker::Internet.domain_name}"
    end
  end
end

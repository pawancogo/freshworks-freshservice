# frozen_string_literal: true

module StatusPage
  module ServiceComponents
    module CommonHelper

      def generate_publishable_services_response(ids)
        mock_data = ids.map do |id|
          {
            "id": 1,
            "name": Faker::App.name,
            "type": 'Service',
            "status": %w(1 5 10 20 30).sample,
            "group_id": 0,
            "components": [],
            "workspace_id": 2,
            "active": [true, false].sample,
            "external_entity_id": id
          }
        end
        { service_components: mock_data }
      end
    end
  end
end


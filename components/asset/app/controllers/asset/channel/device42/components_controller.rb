# frozen_string_literal: true
module Asset
  module Channel
    module Device42
      class ComponentsController < Asset::ComponentsController
        include CommonConcern

        before_action :remove_empty_components, only: [:create, :update]

        def create
          if @valid_data.present?
            create_helper(@valid_data)
          else
            head :ok
          end
        end

        def update
          if @valid_data.present?
            update_helper(@valid_data)
          else
            head :ok
          end
        end

        private

        def remove_empty_components
          @valid_data = []
          components_data = params[cname].to_h[:component_data]
          components_data.each do |c_data|
            @valid_data << c_data unless c_data.all? { |_key, value| value.blank? || value.empty? }
          end
          @valid_data
        end

        def check_active_asset
        end
      end
    end
  end
end

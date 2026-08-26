# frozen_string_literal: true
module Software
  module Channel
    module Device42
      class ApplicationsController < Software::ApplicationsController
        include CommonConcern
        before_action :add_filter_conditions, only: [:index]
        before_action :add_additional_details, only: [:create]

        def create
          @item.skip_mandatory_field_check = true
          super
        end

        def update
          @item.skip_mandatory_field_check = true
          super
        end

        private

        def permittable_params
          return Software::ApplicationConstants::DEVICE42_FIELDS if action_name.to_sym.eql?(:update)
          super
        end

        def fix_author_type
          params[cname][:author_type] = Cmdb::Application::AUTHOR_TYPE[:device42]
        end

        def add_filter_conditions
          filters = @app_filter.wf_filter
          filter_conditions = []
          filters.each do |filter, value|
            filter_hash = {}
            filter_hash['condition'] = filter
            filter_hash['operator'] = 'is_in'
            filter_hash['value'] = value
            filter_conditions << filter_hash
          end
          params['filter'] = filter_conditions.to_json
        end

        def add_additional_details
          @item.set_category
          @item.set_workspace
          @item.status_id = Cmdb::Application::STATUS_KEYS_BY_LABELS[:discovered] if @item.status_id.nil?
        end
      end
    end
  end
end

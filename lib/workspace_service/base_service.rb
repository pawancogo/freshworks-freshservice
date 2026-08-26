# frozen_string_literal: true
module WorkspaceService
  class BaseService < ApplicationService
    def entity
      raise NotImplementedError, "You must implement the entity method"
    end

    def validator
      raise NotImplementedError, "You must implement the validator method"
    end

    def scoper
      raise NotImplementedError, "You must implement the scoper method"
    end

    def post_save_actions(_item, _params)
    end

    def post_update_actions(_item, _params)
    end

    def transform_params(_params, _action, item = nil)
      raise NotImplementedError, "You must implement the transform_params method"
    end

    def transform_before_validation(_params, _action)
      raise NotImplementedError, "You must implement the transform_before_validation method"
    end
  end
end

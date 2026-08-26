# frozen_string_literal: true
module MkpOrchestrationAppsConstant
  VERIFY_CREDENTIAL = {
    TANIUM: {
      content_type: 'application/json',
      http_method: 'get',
      rest_url: '/plugin/products/asset/v1/assets?limit=1'
    }
  }

  GET_FIELDS = {
    TANIUM: {
      content_type: 'application/json',
      http_method: 'get',
      rest_url: '/plugin/products/asset/v1/attributes'
    }
  }

  GET_ENTITIES = {
    TANIUM: {
      content_type: 'application/json',
      http_method: 'get',
      rest_url: '/plugin/products/asset/v1/entities'
    }
  }
end

# frozen_string_literal: true
module Signature
  class RequestBlueprint < ApplicationBlueprint
    view :basic do
      fields :id, :sign_request_id, :signature_id,
             :email_id, :state, :name, :created_at, :meta_info
    end

    view :private_api do
      fields :id, :email_id, :state, :name, :created_at, :meta_info
    end
  end
end

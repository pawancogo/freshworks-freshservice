# frozen_string_literal: true

module Communication
  class CommunicationChannelBlueprint < ApplicationBlueprint
    view :skeleton do
      fields :id, :communication_id, :workspace_id, :channel_type, :notifiers, :meta_info
    end

    view :association_view do
      fields :channel_type, :notifiers
    end

    view :central_skeleton_lite do
      field :channel_hash, name: :channel_type
      field :enrich_notifiers_with_type_info, name: :notifiers
      field :meta_info do |obj|
        obj.meta_info&.except('join_url', 'password')
      end
      field :remote_integratable_id
    end
  end
end

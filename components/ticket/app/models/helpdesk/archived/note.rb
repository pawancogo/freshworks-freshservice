# frozen_string_literal: true

module Helpdesk
  class Archived::Note < Helpdesk::Note
    def push_to_central_v2(params = nil)
      return super(params) if params
      params = collect_properties_v2
      central_params = params
      if params[:central_operation].eql?(:destroy)
        central_params = params.merge!(
          archived: false,
          payload_type: 'archived_note_destroy',
          parent_class_name: 'Helpdesk::Note'
        )
      end
      if params[:central_operation].eql?(:update)
        central_params = params.merge!(
          archived: true,
          payload_type: 'archived_note_create',
          parent_class_name: 'Helpdesk::Note'
        )
      end
      super(central_params)
    end

    def push_unarchived_central_payload
      params = collect_properties_v2
      central_params = params.merge!(
        archived: false,
        payload_type: 'archived_note_destroy',
        parent_class_name: 'Helpdesk::Note'
      )
      push_to_central_v2(central_params)
    end
  end
end

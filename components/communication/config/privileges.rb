# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  manage_tickets do
    resource :"communication/ticket/communication", only: [:create, :index, :show, :preview, :attachment_transcripts ], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :module_id }
  end
  delete_meeting do
    resource :"communication/ticket/communication", only: [:destroy], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :module_id }, visible_to: [:business_agent]
  end
end

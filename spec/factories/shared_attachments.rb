# frozen_string_literal: true

FactoryBot.define do
  factory :shared_attachment, class: 'Helpdesk::SharedAttachment' do
    shared_attachable_type { Communication::CommunicationArtifact }
    shared_attachable_id { 1 }
    account_id { 1 }
    attachment_id { 1 }
  end
end

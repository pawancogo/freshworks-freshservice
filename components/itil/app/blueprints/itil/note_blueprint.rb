class Itil::NoteBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    fields :deleted, :notable_id, :notable_type
  end

  view :central_heavy_fields do
    fields :body, :body_html, :to_emails, :cc_emails, :header_info
  end

  view :central_skeleton do
    fields :private
  end

  view :central_associations do
    association :notable, blueprint: -> (notable) { notable.blueprint }, view: :polymorphic_associated_skeleton
    association :user, blueprint: UserBlueprint, view: :associated_skeleton
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :associated_skeleton
  end

  view :summary do 
     fields :id, :created_at, :updated_at
     field :body_html, name: :body
     field :body, name: :body_text
     field :user_id
     field :to_emails, name: :notify_emails 
  end 

  view :detail do
    include_view :summary
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :public_api
  end

  view :private_api_show do
    include_view :summary
    field :private, if: ->(_obj, options) { options.dig(:private) }
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    association :cloud_files, view: :private_api, blueprint: Helpdesk::CloudFileBlueprint
    association :user, view: :private_itil_note_show, blueprint: UserBlueprint
  end

  view :private_api_index do
    include_view :private_api_show
    field :private, if: ->(_obj, options) { options.dig(:private) }
    association :user, view: :private_itil_note_show, blueprint: UserBlueprint, if: ->(_obj, options) { options[:include]&.include?('user') }
  end

  view :channel_approval_note do
    field :human_display_id do |obj|
      obj.notable.human_display_id
    end
    field :body do |obj|
      obj.body.truncate(ServiceBot::Constants::TRUNCATED_TEXT_SIZE)
    end
    field :subject do |obj|
      obj.notable.subject
    end
  end
end

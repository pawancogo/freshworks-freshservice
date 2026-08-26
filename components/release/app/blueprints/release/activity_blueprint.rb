# frozen_string_literal: true
module Release
  class ActivityBlueprint < ApplicationBlueprint
    view :skeleton do
      fields :id, :created_at
    end

    view :index do
      include_view :skeleton

      # in case of legacy activities, there was only content
      # we're retaining legacy behaviour
      field :sub_contents do
        []
      end

      field :actor do |activity|
        {
          id: activity.user.id,
          name: activity.user.name
        }
      end

      field :content do |activity, options|
        transformer = ActivitiesLog::Transformers::ActivityTransformer.new
        data = options[:activity_data][activity.id]

        # TODO: Once ember release is enabled for all customers, remove ACCEPTED_ACTIVITY_DESCRIPTIONS and update the string in translation file
        description = Itil::ReleaseConstants::ACCEPTED_ACTIVITY_DESCRIPTIONS.include?(activity.description) ? activity.description : activity.short_descr
        content = Liquid::Template.parse(h I18n.t(description)).render(data.merge(
          'user_path' => '',
          'notable_path' => transformer.generate_link(
            {
              type: activity.notable.central_v2_target,
              id: activity.notable.display_id,
              name: activity.notable.subject
            }
          )
        )).strip
        content[0] = content[0].upcase
        content
      end
    end
  end
end

# frozen_string_literal: true
module Helpdesk
  class ActivityTransformer < Blueprinter::Transformer
    include ApiActivitiesConstants
    include Catalog::Multilingual::TranslationsHelper

    def transform(result_hash, object, _options = {})
      @translation_cache = _options[:translation_cache]
      return if object.user.blank?
      return if Account.current.ticket_archival? && SKIPPED_MODELS.include?(object.notable_type)
      object.activity_data = object.activity_data.with_indifferent_access
      activity_data_hash = {
        id: object.id,
        object_id: object_identifier(object),
        object_type: object.notable_type,
        title: notable_title(object),
        performer: performer(object),
        performed_at: Time.at(object.created_at.to_i).utc,
        actions: [activity_info(object)]
      }
      result_hash.merge!(activity_data_hash)
    end

    private

    def object_identifier(object)
      case object.notable_type
      when *DISPLAY_ID_NOTABLES
        object.notable&.display_id
      else
        object.notable_id
      end
    end

    def notable_title(object)
      return object.activity_data[:title] if TITLE_IN_DATA_TYPE.include?(object.notable_type) || object.notable.nil?
      h(object.notable)
    end

    def performer(object)
      {
        type: :user,
        performer_type: performing_user(object)
      }
    end

    def performing_user(object)
      user = object.user
      {
        id: user.id,
        name: user.name,
        avatar: user.avatar_url_with_expiry(:thumb, nil, 7.days.to_i),
        is_agent: user.agent?,
        deleted: user.deleted,
        job_title: user.job_title,
        belongs_to_workspace_ids: user.belongs_to_workspace_ids
      }.tap do |hsh|
        next unless User.current.privilege?(:view_contacts)
        hsh[:email] = user.email
        hsh[:phone] = user.phone
        hsh[:mobile] = user.mobile
      end
    end

    def activity_info(object)
      content = {}
      act_name = activity_name(object)
      action = SUMMARY_MAP_ACTION_BY_NAME[act_name]
      type = SUMMARY_MAP_TYPE_BY_NAME[act_name]
      action_content = ActivitiesActionBuilder.new(action, object.activity_data, act_name, @translation_cache).call
      return { type: type, content: action_content } unless action_content.nil?
      if !CONTENT_LESS_TYPES.include?(type) && object.activity_data['eval_args'].nil?
        object.activity_data.each_pair do |k, v|
          key = k.to_s.split('_').last
          next unless key.present? && ALLOWED_CONTENT_SUFFIX.include?(key)
          value = h(v)
          content[k] = REQUESTED_ITEM_ACTION_TYPES.include?(type) ? get_item_translated_value(object.activity_data['item_id'], value, @translation_cache) : value
        end
      end
      { type: type, content: content }
    end

    def activity_name(object)
      action_long = object.description.split(ACTIVITIES_PREFIX)
      action = action_long.last.chomp('_none').chomp('_msp').chomp('.long')
      action.tr!('.', '_')
      action
    end
  end
end

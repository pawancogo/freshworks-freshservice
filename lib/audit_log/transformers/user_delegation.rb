# frozen_string_literal: true

module AuditLog
  module Transformers
    class UserDelegation < AuditLog::Transformers::Base
      def transform_description
        @delegation_properties = @entry[:content][:properties] || {}
        @changes = @entry[:content][:changes] || {}
        humanize_state_changes(@action.to_sym)
      end

      private

      def humanize_state_changes(action)
        humanized_changes = [main_message(action)]
        humanized_changes.concat(date_changes(action)) if action == :create
        humanized_changes.concat(end_date_change) if action == :update && @changes[:end_date]
        humanized_changes.concat(note_change(action)) if note_present?(action)
        humanized_changes.compact
      end

      def main_message(action)
        case action
        when :create
          t('delegation_create', actor_name: actor_name, delegatee_name: delegatee_name, target_user_name: target_user_name)
        when :update
          t('delegation_update', actor_name: actor_name, target_user_name: target_user_name)
        when :destroy
          t('delegation_destroy', actor_name: actor_name, target_user_name: target_user_name)
        end
      end

      def date_changes(action)
        return [] unless action == :create
        [].tap do |dates|
          dates << "#{t('delegate_from')}: #{@changes[:start_date].last}" if @changes[:start_date]&.last
          dates << "#{t('delegate_until')}: #{@changes[:end_date].last}" if @changes[:end_date]&.last
        end
      end

      def end_date_change
        return [] unless @changes[:end_date]
        ["#{t('delegate_until')}: #{@changes[:end_date].first} To #{@changes[:end_date].last}"]
      end

      def note_change(action)
        note = (action == :create) ? @changes[:notes].last : (@changes[:notes]&.last || @delegation_properties[:notes])
        return [] if note.blank?
        [t('delegation_note', content: note)]
      end

      def note_present?(action)
        if action == :create
          @changes[:notes]&.last.present?
        else
          (@changes[:notes]&.last || @delegation_properties[:notes]).present?
        end
      end

      def actor_name
        get_user_name(@entry.dig(:actor, :id)) || @entry.dig(:content, :properties, :actor, :name)
      end

      def target_user_name
        get_user_name(@delegation_properties[:user_id]) || @delegation_properties[:user_name]
      end

      def delegatee_name
        @delegation_properties[:delegatee_name] || begin
          delegatee_id = @changes[:delegate_id]&.last || @delegation_properties[:delegatee_id]
          get_user_name(delegatee_id)
        end
      end

      def object_name(properties)
        @delegation_properties[:user_name]
      end

      def t(key, options = {})
        I18n.t("portal.profile.#{key}", **options)
      end
    end
  end
end

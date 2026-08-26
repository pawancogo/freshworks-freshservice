# frozen_string_literal: true
module MultiLingual
  class OutdateTranslationWorker < BaseWorker
    sidekiq_options queue: :multi_lingual

    def perform(args)
      set_current_user(args)
      set_current_workspace(args[:workspace_id])
      load_translate_object(args[:class_name], args[:object_id])
      mark_translations_outdated
      nullify_outdated_translations(args[:keys])
    end

    private

    def current_account
      Account.current
    end

    def set_current_workspace(workspace_id)
      current_account.workspaces.find_by(display_id: workspace_id).make_current
    end

    def current_workspace
      Workspace.current
    end

    def mark_translations_outdated
      current_workspace.language_mappings.where(module_type: language_mapping_module).each { |object| object.update(status: MultiLingual::UploadConstants::UPLOAD_FILE_STATUS_BY_KEY[:outdated]) }
    end

    def nullify_outdated_translations(keys)
      translation_update_scoper.each do |object|
        translated_vals = object.translated_values
        translation_keys_to_be_nullified(keys).each do |key|
          translated_vals[key] = ''
        end
        object.update(outdated: true, translated_values: translated_vals)
      end
    end

    def language_mapping_module
      @object.language_mapping_mod_type
    end

    def translation_update_scoper
      @object.translation_scoper
    end

    def translation_keys_to_be_nullified(keys)
      keys.each_with_object([]) do |key, arr|
        arr << "translated_#{key}".to_sym
      end
    end

    def load_translate_object(class_name, object_id)
      @object = class_name.constantize.find_by(id: object_id, account_id: current_account.id, workspace_id: current_workspace.display_id)
    end
  end
end

# frozen_string_literal: true
module MultiLingual
  module OutdateTranslations
    extend ActiveSupport::Concern

    module ClassMethods
      def clear_stale_translations(options = {})
        after_commit :remove_translations, on: [:create, :update], if: :outdate_translations?
      end
    end

    def remove_translations(options = {})
      SidekiqWorker.enqueue(MultiLingual::OutdateTranslationWorker, { object_id: id, account_id: account_id, workspace_id: workspace_id, class_name: class_name, keys: keys_to_be_nullified } )
    end

    def outdate_translations?
      false
    end

    def keys_to_be_nullified
      []
    end

    private

    def class_name
      self.class.name
    end
  end
end

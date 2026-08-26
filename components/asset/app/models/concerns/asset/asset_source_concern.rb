# frozen_string_literal: true
module Asset
  module AssetSourceConcern
    extend ActiveSupport::Concern

    included do
      before_save :set_create_update_sources
      after_save :upsert_source_mapping, if: -> { !from_cloud_discovery }
      after_save :upsert_cloud_source_mappings, if: :from_cloud_discovery
    end

    def set_create_update_sources
      set_author
      is_workflow = Thread.current[:"va_action_#{id}_#{Account.current.id}"]
      if is_workflow.present?
        set_last_updated(Cmdb::CmdbHelper::WORKFLOW_AUTHOR)
      else
        set_last_updated(Cmdb::CmdbHelper::USER_AUTHOR, User.current&.id) unless from_discovery || from_cloud_discovery
      end
    end

    def set_author
      return if author_type.present?
      # we are checking for mkp sources since from cloud and native discovery sources, author is set at worker level
      author = RequestStore.store[:discovery_author].presence
      if author
        self.author_type = Cmdb::CmdbHelper::AUTHORS_LABEL.key(author)
        self.author_id = nil
      else
        self.author = User.current
      end
    end

    def set_last_updated(src, id = nil)
      if from_mkp_discovery
        self.last_updated_source = Cmdb::CmdbHelper::AUTHORS_LABEL.key(RequestStore.store[:discovery_author])
        self.last_updated_source_id = nil
      else
        self.last_updated_source = src
        self.last_updated_source_id = last_updated_source.eql?(Cmdb::CmdbHelper::USER_AUTHOR) ? User.current&.id : id
      end
    end

    def detect_source
      author = RequestStore.store[:discovery_author].presence
      author ||= Thread.current[:"va_action_#{id}_#{Account.current.id}"].present? ? Cmdb::CmdbHelper::WORKFLOW_AUTHOR : Cmdb::CmdbHelper::USER_AUTHOR
      author
    end

    def upsert_source_mapping
      source_name = detect_source
      source = Cmdb::ConfigItemSource.find_by(value: source_name)
      log_and_raise_error(source_name) if source.blank?
      src_mapping_record = source_mappings.find_by(source_id: source.choice_id)
      if src_mapping_record.present?
        src_mapping_record.update(updated_at: Time.zone.now)
      else
        source_mappings.create(source_id: source.choice_id)
      end
    end

    def log_and_raise_error(source_name)
      Rails.logger.info("Unable to find Asset source entry for the account #{Account.current.id} with author - #{source_name}")
      errors.add(:base, "Unable to find Asset source entry for author - #{source_name}") and raise ActiveRecord::Rollback
    end

    def created_by_source
      I18n.t("cmdb.items.filters.#{Cmdb::CmdbHelper::ASSET_AUTHORS_BY_NAME[author_type]}_label")
    end

    def last_updated_by_source
      I18n.t("cmdb.items.filters.#{Cmdb::CmdbHelper::ASSET_AUTHORS_BY_NAME[last_updated_source]}_label") if last_updated_source.present?
    end

    def created_by_user
      fetch_user(author_id) if author_type.eql?(Cmdb::CmdbHelper::USER_AUTHOR)
    end

    def last_updated_by_user
      fetch_user(last_updated_source_id) if last_updated_source.eql?(Cmdb::CmdbHelper::USER_AUTHOR)
    end

    def created_user_name
      fetch_user(author_id)&.[](:value) if author_type.eql?(Cmdb::CmdbHelper::USER_AUTHOR)
    end

    def created_user_id
      author_id if author_type.eql?(Cmdb::CmdbHelper::USER_AUTHOR)
    end

    def last_updated_user_name
      fetch_user(last_updated_source_id)&.[](:value) if last_updated_source.eql?(Cmdb::CmdbHelper::USER_AUTHOR)
    end

    def last_updated_user_id
      last_updated_source_id if last_updated_source.eql?(Cmdb::CmdbHelper::USER_AUTHOR)
    end

    def created_user_info
      return if !author_type.eql?(Cmdb::CmdbHelper::USER_AUTHOR)
      user = fetch_user(author_id)
      return nil if user.blank?
      [ author_id, user[:value] ]
    end

    def last_updated_user_info
      return if !last_updated_source.eql?(Cmdb::CmdbHelper::USER_AUTHOR)
      user = fetch_user(last_updated_source_id)
      return nil if user.blank?
      [ last_updated_source_id, user[:value] ]
    end

    def source_labels
      return if sources.blank?
      user_workflow_labels = []
      all_labels = []
      sources.each do |source|
        if [Cmdb::CmdbHelper::USER_AUTHOR, Cmdb::CmdbHelper::WORKFLOW_AUTHOR].include?(source.value)
          user_workflow_labels << I18n.t("cmdb.items.filters.#{Cmdb::CmdbHelper::ASSET_SOURCES_BY_NAME[source.value]}_label")
        else
          all_labels << I18n.t("cmdb.items.filters.#{Cmdb::CmdbHelper::ASSET_SOURCES_BY_NAME[source.value]}_label")
        end
      end
      all_labels.concat(user_workflow_labels).join(', ')
    end

    def api_asset_sources
      return if sources.blank?
      sources.map { |source| source.value }
    end

    private

    def fetch_user(user_id)
      user = Account.current.users.unscoped.find_by(id: user_id, account_id: Account.current.id) rescue nil
      result = { value: user.deactivated_name_with_crown_without_suffix.html_safe, href: "/users/#{user.id}" } if user.present?
      result
    end
  end
end

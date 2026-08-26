# frozen_string_literal: true
module Solution
  class ArticleVersion < ApplicationRecord
    self.table_name = :solution_article_versions

    belongs_to_account
    belongs_to :created_by, class_name: 'User', foreign_key: 'created_by', optional: true
    belongs_to :updated_by, class_name: 'User', foreign_key: 'updated_by', optional: true
    belongs_to :article, -> { with_deleted }, class_name: 'Solution::Article', inverse_of: :versions

    validates :article_id, :account_id, presence: true

    before_save :add_version_name

    enum status: { draft: 1, published: 2, in_review: 3, edits_suggested: 4, approved: 5}

    def self.published_ids(versions)
      Solution::ArticleVersion::PublishedIds.new(versions: versions).call
    end

    def name
      additional_data[:name]
    end

    def restored_from
      article.versions.find_by(id: restore_id)
    end

    def attachments
      article.attachments.where(id: attachment_ids)
    end

    def cloud_attachments
      article.cloud_files.where(id: cloud_file_ids)
    end

    def attachment_ids
      additional_data[:attachments]
    end

    def cloud_file_ids
      additional_data[:cloud_attachments]
    end

    def name=(new_name)
      self.additional_data = { name: new_name }
    end

    def version_restored_id=(new_id)
      self.additional_data = { version_restored_id: new_id}
    end

    def update_restore_id
      current.version_restored_id = id
      current.save
    end

    def restore
      article.attachment_params = attachment_params
      article.update(title: title, description: description, status: Solution::ArticleVersion.statuses[:draft]) && update_restore_id
    end

    def additional_data=(values)
      new_additional_data = additional_data.deep_merge(values)
      super(new_additional_data)
    end

    def additional_data
      (self[:additional_data] || {}).with_indifferent_access
    end

    def as_blueprint(options = {view: :show, root: :article_version})
      Solution::ArticleVersionBlueprint.render_as_json(self, options)
    end

    def current
      @_current ||= article.current_version
    end

    private

    def version_name
      "V.#{article.versions.size + 1}"
    end

    def add_version_name
      self.additional_data = { name: version_name }.merge(additional_data)
    end

    def restore_id
      additional_data[:version_restored_id]
    end

    def cloud_file_ids_as_hashed
      cloud_file_ids.to_a.map { |id| { id: id } }
    end

    def attachment_params
      { private_attachments: { attachments: attachment_ids.to_a, cloud_attachments: cloud_file_ids_as_hashed, cloud_file_ids_before_update: article.cloud_files.map(&:id) } }
    end
  end
end

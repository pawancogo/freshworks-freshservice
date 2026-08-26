# frozen_string_literal: true

module Solution
  class ArticleVersionCreate
    def initialize(article:)
      @article = article
      @params = article.attachment_params || {}
    end

    def call
      allow_version_create? && new_version.save && new_version
    end

    def success?
      new_version.persisted?
    end

    private

    def new_version
      @_new_version ||= Solution::ArticleVersion.new(version_params)
    end

    def version_params
      {
        title: @article.title,
        status: @article.status,
        description: @article.description,
        created_by: User.current,
        updated_by: User.current,
        article_id: @article.id,
        additional_data: new_version_attachments_info.compact_blank
      }
    end

    def new_version_attachments_info
      {
        attachments: attachment_ids,
        cloud_attachments: cloud_attachment_ids
      }
    end

    def allow_version_create?
      !@article.external? && (((%w[title description] & @article.saved_changes.keys).any?) || attachments_modifed? || cloud_attachments_modified?)
    end

    def attachments_modifed?
      attachment_from_params && (attachment_added? || attachment_removed?)
    end

    def attachment_from_params
      @_attachment_from_params ||= article_attachment_params[:attachments]
    end

    def attachment_added?
      (attachment_from_params - current_version&.attachment_ids.to_a).present?
    end

    def attachment_removed?
      (version_attachments - attachment_from_params).present?
    end

    def version_attachments
      current_version ? current_version.attachment_ids.to_a : article_attachment_ids
    end

    def article_attachment_params
      @_article_attachment_params ||= @params[:private_attachments] || @params[:public_attachments] || {}
    end

    def current_version
      @_current_version ||= @article.current_version
    end

    def attachment_ids
      @params[:public_attachments] ? public_api_attachments : article_attachment_params[:attachments]
    end

    def public_api_attachments
      current_version ? current_version.attachment_ids.to_a + attachment_added_using_public_api : article_attachment_ids
    end

    def attachment_added_using_public_api
      article_attachment_ids - article_attachment_params[:attachment_ids_before_update].to_a
    end

    def article_attachment_ids
      @_article_attachment_ids ||= @article.attachments.map(&:id)
    end

    def cloud_file_ids
      @_cloud_file_ids ||= @article.cloud_files.map(&:id)
    end

    def cloud_attachment_ids
      if cloud_attachments_modified?
        params_passed_cloud_file_ids + newly_added_cloud_attachments
      else
        version_cloud_files
      end
    end

    def params_passed_cloud_file_ids
      article_attachment_params[:cloud_attachments].filter_map { |attachment| attachment[:id] }
    end

    def version_cloud_files
      @_version_cloud_files ||= current_version ? current_version_cloud_attachment_ids : cloud_file_ids
    end

    def current_version_cloud_attachment_ids
      current_version.cloud_file_ids.to_a
    end

    def newly_added_cloud_attachments
      @_newly_added_cloud_attachments ||= cloud_file_ids - article_attachment_params[:cloud_file_ids_before_update].to_a
    end

    def existing_cloud_attachments_added?
      (params_passed_cloud_file_ids - version_cloud_files).present?
    end

    def cloud_attachments_added?
      newly_added_cloud_attachments.present? || existing_cloud_attachments_added?
    end

    def cloud_attachments_removed?
      (version_cloud_files - params_passed_cloud_file_ids).present?
    end

    def cloud_attachments_modified?
      @_cloud_attachments_modified ||= article_attachment_params[:cloud_attachments] && (cloud_attachments_added? || cloud_attachments_removed?)
    end
  end
end

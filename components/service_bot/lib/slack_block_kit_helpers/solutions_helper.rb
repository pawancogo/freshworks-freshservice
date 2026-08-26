# frozen_string_literal: true

module SlackBlockKitHelpers
  class SolutionsHelper
    def self.url(article, params)
      ":spiral_note_pad: <#{article.direct_url}#{article.external? ? "" : "?trace_id=#{params[:trace_id]}&conversation_id=#{params[:conversation_id]}" }|#{article.title}>"
    end

    def self.url_msteams(article, params)
      "​📖​ [#{article.title}](#{article.direct_url}#{article.external? ? "" : "?trace_id=#{params[:feedback_meta][:trace_id]}&conversation_id=#{params[:feedback_meta][:conversation_id]}"})"
    end
  end
end

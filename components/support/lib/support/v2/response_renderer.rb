# frozen_string_literal: true

module Support::V2::ResponseRenderer
  include Support::V2::PageMetaGenerator

  private

  def portal_context_v2(status)
    @portal ||= current_portal
    @current_page_token ||= current_page_token
    @page_title ||= page_title(status)
  end

  def render_response(payload: {}, status: :ok, redirect_url: nil)
    respond_to do |format|
      format.html do
        return redirect_to redirect_url if redirect_url
        portal_context_v2(status)
        render_support_v2_html(payload, status)
      end

      format.json { render json: payload, status: status }

      format.any do
        render_support_v2_html(payload, status)
      end
    end
  end

  def render_support_v2_html(payload, status)
    render html: '', layout: "support_v2", status: status,
           locals: html_payload(payload: payload, status: status)
  end

  def html_payload(payload:, status:)
    { page_data: sanitize_json(payload), status: status }
  end

  def sanitize_json(payload)
    json_escape(payload.to_json.html_safe)
  end
end

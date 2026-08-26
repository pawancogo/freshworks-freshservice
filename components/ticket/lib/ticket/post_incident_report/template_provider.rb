# frozen_string_literal: true

module Ticket
  module PostIncidentReport
    module TemplateProvider
      def fetch_pir_template_content(id, timeline_as_table: false)
        view = ActionView::Base.with_empty_template_cache.new(ActionView::LookupContext.new(Rails.root.join('app/views')), {}, nil)
        @pir_template = Account.current.post_incident_report_templates.find_by(id: id)
        view.render(
          template: 'helpdesk/ticket/pir_template_docx_view',
          locals: {
            template: @pir_template,
            content_html: timeline_as_table ? fetch_content_with_timeline_as_table : @pir_template.template_data
          }
        )
      end

      private

      def fetch_content_with_timeline_as_table
        begin
          content_html = Nokogiri::HTML(@pir_template.template_data)
          incident_overview_timeline = content_html.xpath('//div[contains(@id, "incident-overview-timeline")]')

          return content_html.to_s if incident_overview_timeline.blank?

          creation_time = extract_time(content_html, '#incident-creation')
          promoted_major_time = extract_time(content_html, '#promoted-major-incident')
          acknowledged_time = extract_time(content_html, '#acknowledged-by-agent')
          resolution_time = extract_time(content_html, '#incident-resolution')

          creation_time_title = extract_title(content_html, '#incident-creation')
          promoted_major_time_title = extract_title(content_html, '#promoted-major-incident')
          acknowledged_time_title = extract_title(content_html, '#acknowledged-by-agent')
          resolution_time_title = extract_title(content_html, '#incident-resolution')

          timeline_title = content_html.xpath('//strong[contains(@id, "incident-overview-title")]')

          content_html.xpath('//div[contains(@id, "incident-overview-timeline")]').remove
          targeted_elements = content_html.xpath('//div[contains(@id, "incident-overview")]')

          return content_html.to_s if timeline_title.blank?

          targeted_element = targeted_elements.first
          content_to_insert = <<-HTML
            <div style="font-size: 16px;"><strong>Incident overview</strong></div>
            <div><br></div>
            <table style="width: 100%; border-top: 1px solid #cfd7df; border-left: 1px solid #cfd7df; font-size: 14px;">
              <tbody>
                <tr style="background-color: rgb(235, 239, 243); color: #12344d;">
                  <td style="width: 25%; padding: 8px 12px; text-align: center;"><strong>#{creation_time_title}</strong></td>
                  <td style="width: 25%; text-align: center; padding: 8px 12px;"><strong>#{promoted_major_time_title}</strong></td>
                  <td style="width: 25%; text-align: center; padding: 8px 12px;"><strong>#{acknowledged_time_title}</strong></td>
                  <td style="width: 25%; padding: 8px 12px; text-align: center;"><strong>#{resolution_time_title}</strong></td>
                </tr>
                <tr style="color: #475867;">
                  <td style="width: 25%; padding: 8px 12px; text-align: center;" id="incident-creation">#{creation_time}</td>
                  <td style="width: 25%; padding: 8px 12px; text-align: center;" id="promoted-major-incident">#{promoted_major_time}</td>
                  <td style="width: 25%; padding: 8px 12px; text-align: center;" id="acknowledged-by-agent">#{acknowledged_time}</td>
                  <td style="width: 25%; padding: 8px 12px; text-align: center;" id="incident-resolution">#{resolution_time}</td>
                </tr>
              </tbody>
            </table>
            <div><br></div>
            <div><br></div>
          HTML

          targeted_element.inner_html = content_to_insert
          content_html.to_s
        rescue => e
          Rails.logger.error("Error while fetching pir_template content: #{e.message}")
          @pir_template.template_data.to_s
        end
      end

      def extract_time(content_html, selector)
        time_element = content_html.at_css(selector)
        time_element ? time_element.css('div:nth-child(2)').text.strip : ""
      end

      def extract_title(content_html, selector)
        title_element = content_html.at_css(selector)
        title_element ? title_element.css('div')[0].text.strip : ""
      end
    end
  end
end

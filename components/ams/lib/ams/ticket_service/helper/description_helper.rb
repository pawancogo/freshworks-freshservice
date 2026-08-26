# frozen_string_literal: true

module Ams
  class TicketService
    module Helper
      module DescriptionHelper
        private

        def construct_description(description)
          # sanitization is handled in AMS end for description
          "<div id='alert_incident_info'><div>#{description['description']}</div>\
          <table><tbody>\
          <tr>\
          <td class='alert-incident-info-key'>Created Time</td>\
          <td class='alert-incident-info-value format-date'>#{formated_date(Time.zone.parse(description['created_time']).in_time_zone(Account.current.time_zone), {format: :short_day_with_month_and_time, include_year: true})}</td>\
          </tr>\
          <tr>\
          <td class='alert-incident-info-key'>Integration Name</td>\
          <td class='alert-incident-info-value'>#{CGI.escapeHTML(description['integration_name'])}</td>\
          </tr>\
          <tr>\
          <td class='alert-incident-info-key'>Node</td>\
          <td class='alert-incident-info-value'>#{CGI.escapeHTML(description['node']) if description['node'].present?}</td>\
          </tr>\
          <tr>\
          <td class='alert-incident-info-key'>Metric Name</td>\
          <td class='alert-incident-info-value'>#{CGI.escapeHTML(description['metric_name']) if description['metric_name'].present?}</td>\
          </tr>\
          <tr>\
          <td class='alert-incident-info-key'>Metric Value</td>\
          <td class='alert-incident-info-value'>#{CGI.escapeHTML(description['metric_value']) if description['metric_value'].present?}</td>\
          </tr>\
          <tr>\
          <td class='alert-incident-info-key'>Resource</td>\
          <td class='alert-incident-info-value'>#{CGI.escapeHTML(description['resource']) if description['resource'].present?}</td>\
          </tr>\
          <tr>\
          <td class='alert-incident-info-key'>Alert Tags</td>\
          <td class='alert-incident-info-value'>#{CGI.escapeHTML(description['tags'].join(', ')) if description['tags'].present?}</td>\
          </tr>\
          #{generate_additional_info(description['additional_info']) if description['additional_info'].present?}
          </tbody></table></div>"
        end

        def generate_additional_info(additional_info)
          return '' if additional_info.blank?
          html_content = "<tr>\
                        <td class='alert-incident-info-key'>Additional Info</td>\
                        <td><table class='additional-info'><tbody>"
          additional_info.each do |key, value|
            html_content += "<tr>\
                            <td class='alert-incident-info-key'>#{CGI.escapeHTML(key.to_s)}</td>\
                            <td class='alert-incident-info-value'>#{CGI.escapeHTML(value.to_s)}</td>\
                          </tr>"
          end
          html_content += '</tbody></table></td></tr>'
          html_content
        end
      end
    end
  end
end

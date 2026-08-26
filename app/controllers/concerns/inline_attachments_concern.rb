# frozen_string_literal: true
module InlineAttachmentsConcern
  extend ActiveSupport::Concern

  include Itil::ServiceAuth

  BASE_DOMAIN = "attachment.#{AppConfig[:base_domain][Rails.env]}".freeze

  class_methods do
    def refresh_inline_attachment_retry(msg, exception, worker_name)
      begin
        account_id = msg['account_id']
        Sharding.select_shard_of(account_id) do
          Account.fetch_by_id(account_id).make_current
          SidekiqWorker.enqueue(worker_name, msg['args'][0])
          notify_on_retries_exhausted('Refresh Inline Attachments retries exhausted', msg['args'].inspect)
        end
      rescue Exception => e
        Rails.logger.error "Retry handler for refresh inline attachment failed with message #{e.message}"
      ensure
        Account.reset_current
      end
    end
  end

  private

  def get_attachment_meta(content)
    att_hash = []
    newrelic_begin_rescue do
      html_part = Nokogiri::HTML(content)
      html_part.xpath('//img').each do |inline|
        src = inline.get_attribute('src')
        next if src.nil?
        if(src.include?(BASE_DOMAIN))
          uri = URI::parse(src)
          token = CGI::parse(uri.query)['token'][0]
          next if token.nil?
          payload = JSON.parse(jwt_decode64(token.split('.')[1]), {symbolize_names: true})
          att_hash << {
            attachment_id: payload[:id],
            url: src,
            store_type: payload[:type]
          }
        end
      end
    end
    att_hash
  end

  def update_text(html, old_domain, new_domain)
    # made html mutable for adding frozen_string_literal in rspec so rubocop passes
    html = html.dup
    old_url = "https://#{old_domain}"
    new_url = "https://#{new_domain}"
    attachments_meta = get_attachment_meta(html)
    attachments_meta.each do |meta|
      attachment_association = (meta[:store_type] == AppConfig[:attachment][:category][:helpdesk_attachment]) ? :attachments : :itil_attachments
      attachment = Account.current.send(attachment_association).find_by(id: meta[:attachment_id])
      if(attachment)
        one_hop_url = attachment.inline_url
        html.gsub!(meta[:url], one_hop_url)
      end
    end
    html.gsub!(old_url, new_url) if html.include?(old_url)
    html
  end
end

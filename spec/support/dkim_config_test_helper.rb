# frozen_string_literal: true
module Admin
  module DkimConfigTestHelper
    def create_dkim_config(domain: "#{Faker::Internet.domain_word}.com", dkim_config: nil)
      @dkim_config = FactoryBot.build(:dkim_config, email_domain: domain, account_id: @account.id, dkim_config: dkim_config)
      @dkim_config.save
    end

    def destroy_dkim_config
      @dkim_config.destroy if @dkim_config
    end

    def dkim_index_pattern
      result = @account.dkim_configs.each_with_object([]) do |dkim_config, result|
        result << get_dc_pattern(dkim_config)
      end
      { dkim_configs: result, meta: { has_next: @account.dkim_configs.count < ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page] ? false : true } }
    end

    def get_dc_pattern(dkim_config)
      {
        id: dkim_config.id,
        email_domain: dkim_config.email_domain,
        status: dkim_config.status
      }
    end

    def get_dc_show_pattern(dkim_config:, dkim_id:, verified: false)
      result = {}
      result[:dkim_config] = get_dc_pattern(dkim_config)
      result[:dkim_config][:dkim_config] = get_dc_records_pattern(dkim_config: dkim_config, dkim_id: dkim_id, verified: verified)
      result
    end

    def get_dc_verify_pattern(dkim_config:, dkim_id:)
      { status: dkim_config.status, dkim_config: get_dc_records_pattern(dkim_config: dkim_config, dkim_id: dkim_id, verified: true)}
    end

    def get_dc_records_pattern(dkim_config:, dkim_id:, verified: false)
      {
        dkim: [
          {
            host: "fs._domainkey.#{dkim_config.email_domain}",
            verified: verified,
            type: 'CNAME',
            value: "wl#{dkim_id}s1.domainkey.email-stag.com"
          },
          {
            host: "fs2._domainkey.#{dkim_config.email_domain}",
            verified: verified,
            type: 'CNAME',
            value: "wl#{dkim_id}s2.domainkey.email-stag.com"
          },
          {
            host: "fs3._domainkey.#{dkim_config.email_domain}",
            verified: verified,
            type: 'CNAME',
            value: "wl#{dkim_id}s3.domainkey.email-stag.com"
          }
        ],
        spfmx: {
          host: "fsdkim.#{dkim_config.email_domain}",
          verified: verified,
          type: 'CNAME',
          value: 'spfmx18.domainkey.email-stag.com'
        }
      }
    end

    def get_dkim_response_body(verified: false)
      @dkim_id = rand(1000)
      {
        'records' => get_dc_records_pattern(dkim_config: @dkim_config, dkim_id: @dkim_id, verified: verified),
        'verified' => verified,
      }
    end
  end
end

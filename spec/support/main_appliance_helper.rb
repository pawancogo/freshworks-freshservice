# frozen_string_literal: true

module Asset
  module MainApplianceHelper
    def construct_insert_record
      {
        params: {
          version: 'private',
          format: :json,
          configuration: {
            device42_endpoint: "https://#{Faker::Internet.ip_v4_address}",
            discovery_jobs: {
              nmap: '/admin/autodiscover/nmap/add/',
              cloud: '/admin/autodiscover/cloudaccount/add/',
              database: '/admin/autodiscover/databasediscovery/add/'
            }
          }
        }
      }
    end

    def construct_update_record
      {
        params: {
          version: 'private',
          format: :json,
          configuration: {
            device42_endpoint: "https://#{Faker::Internet.ip_v4_address}",
            discovery_jobs: {
              nmap: '/admin/autodiscover/nmap/add/new',
              cloud: '/admin/autodiscover/cloudaccount/add/new',
              database: '/admin/autodiscover/databasediscovery/add/new',
              dhcp: '/admin/autodiscover/dhcp/add/new'
            }
          }
        }
      }
    end

    def construct_request_with_absent_config
      {
        params: {
          version: 'private',
          format: :json,
          configuration: {}
        }
      }
    end

    def construct_request_with_incorrect_config_type
      {
        params: {
          version: 'private',
          format: :json,
          configuration: 'invalid_config'
        }
      }
    end

    def construct_request_with_incorrect_key
      {
        params: {
          version: 'private',
          format: :json,
          invalid_key: {
            nmap: '/incorrect/route'
          }
        }
      }
    end

    def construct_empty_request
      {
        params: {
          version: 'private',
          format: :json
        }
      }
    end

    def construct_request_with_absent_ma_ip
      {
        params: {
          version: 'private',
          format: :json,
          configuration: {
            discovery_jobs: {
              nmap: '/admin/autodiscover/nmap/add/',
              cloud: '/admin/autodiscover/cloudaccount/add/',
              database: '/admin/autodiscover/databasediscovery/add/',
              dhcp: '/admin/autodiscover/dhcp/add/new'
            }
          }
        }
      }
    end

    def construct_request_with_ma_ipv6
      {
        params: {
          version: 'private',
          format: :json,
          configuration: {
            device42_endpoint: "https://#{Faker::Internet.ip_v6_address}",
            discovery_jobs: {
              nmap: '/admin/autodiscover/nmap/add/',
              cloud: '/admin/autodiscover/cloudaccount/add/',
              database: '/admin/autodiscover/databasediscovery/add/',
              dhcp: '/admin/autodiscover/dhcp/add/new'
            }
          }
        }
      }
    end

    def construct_request_with_absent_discovery_jobs
      {
        params: {
          version: 'private',
          format: :json,
          configuration: {
            device42_endpoint: "https://#{Faker::Internet.ip_v4_address}",
            discovery_jobs: {}
          }
        }
      }
    end

    def construct_request_with_absent_route
      {
        params: {
          version: 'private',
          format: :json,
          configuration: {
            device42_endpoint: "https://#{Faker::Internet.ip_v4_address}",
            discovery_jobs: {
              nmap: '/admin/autodiscover/nmap/add/',
              cloud: '/admin/autodiscover/cloudaccount/add/',
              database: '',
              dhcp: '/admin/autodiscover/dhcp/add/new'
            }
          }
        }
      }
    end

    def insert_job_endpoint_record
      configuration = construct_insert_record[:params][:configuration]
      Account.current.configs.new({ config: configuration.to_h, config_type: Config::TYPES[:device42_discovery] }).save!
      configuration
    end
  end
end
